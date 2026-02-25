#!/bin/bash
set -e

# Load environment variables
if [ -f .env ]; then
    source .env
else
    echo "ERROR: .env file not found."
    exit 1
fi

# Fail-safe for Password
if [ -z "$VCENTER_PASSWORD" ]; then
    read -sp "Please enter vCenter Root Password: " VCENTER_PASSWORD
    echo
fi

echo "----------------------------------------------------------"
echo "Starting vCenter Rebuild Process (Automated & Workload Safe)"
echo "----------------------------------------------------------"

# 1. SHUTDOWN & RESET PHASE
echo "[1/7] Executing guaranteed shutdown..."

# Attempt 1: The "Polite" Request (VAMI API)
curl -k -m 5 -X POST -u "root:${VCENTER_PASSWORD}" "https://${VCENTER_IP}:5480/api/appliance/system/shutdown" \
     -H "Content-Type: application/json" \
     -d '{"delay": 0, "reason": "Terraform Rebuild"}' || echo "VAMI API unresponsive."

# --- FETCH THE VM_ID (Required for the steps below) ---
echo "Identifying vCenter VM ID on ESXi..."
VM_ID=$(ssh -o BatchMode=yes -o StrictHostKeyChecking=no root@${ESXI_HOST} "vim-cmd vmsvc/getallvms" | grep 'vcenter' | awk '{print $1}')

if [ -n "$VM_ID" ]; then
    # Attempt 2: The "Landlord" Eviction (ESXi SSH)
    echo "Forcing power-off for VM ID: $VM_ID..."
    ssh -o BatchMode=yes -o StrictHostKeyChecking=no root@${ESXI_HOST} "vim-cmd vmsvc/power.off $VM_ID" || echo "SSH Power-off failed."

    # Attempt 3: The "Scorched Earth" (Delete VM registration)
    echo "Cleaning up VM registration..."
    ssh -o BatchMode=yes -o StrictHostKeyChecking=no root@${ESXI_HOST} "vim-cmd vmsvc/unregister $VM_ID" || echo "SSH Unregister failed."
    # Add this after Attempt 3 if you want to be 100% sure
    echo "Using OVF Tool to verify power-off..."
    $OVFTOOL_BIN --powerOffSource --noSSLVerify \
      vi://root:${ESXI_PASSWORD}@${ESXI_HOST}/${VCENTER_VM_NAME} || echo "OVF Tool shutdown not required."
else
    echo "No vCenter VM found in inventory. Skipping SSH shutdown."
fi

# Reset Terraform state
terraform taint null_resource.deploy_vcenter 2>/dev/null || echo "Nothing to taint."

# 2. State Surgery
echo "[2/7] Clearing inventory objects from state..."
terraform state rm vsphere_host.esxi_host vsphere_compute_cluster.cluster vsphere_datacenter.dc 2>/dev/null || echo "State already clean."

# 3. Manual Verification
echo "[3/7] ACTION REQUIRED: Ensure the 'vcenter' VM is fully deleted."
echo "Check ESXi (${ESXI_HOST}) and remove the VM/folder if it persists."
read -p "Have you manually confirmed 'vcenter' VM and storage is deleted? (y/n): " confirm
if [[ $confirm != "y" ]]; then
    exit 1
fi

# 4. Deploy New vCenter

echo "Scrubbing JSON of v7-incompatible keys..."
# Use a broader match to ensure the lines are deleted regardless of indentation
sed -i '/"template_ova":/d' vcenter_config.json
sed -i '/"ovftool_path":/d' vcenter_config.json

echo "[4/7] Deploying fresh vCenter Appliance..."
terraform apply -target=null_resource.deploy_vcenter \
  -var="vcenter_password=$VCENTER_PASSWORD" \
  -var="vcenter_static_ip=$VCENTER_IP" \
  -var="esxi_host=$ESXI_HOST" \
  -var="esxi_password=$ESXI_PASSWORD" \
  -var="datastore_name=$DATASTORE_NAME" \
  -var="ova_path=$OVA_PATH" \
  -var="gateway=$GATEWAY" \
  -var="distro_path=$DISTRO_PATH" \
  -var="vcsa_deploy_bin=$VCSA_DEPLOY_BIN" \
  -var="ovftool_bin=$OVFTOOL_BIN" \
  -auto-approve

# 5. API Gateway Check
echo "[5/7] Waiting for vCenter API gateway (Envoy)..."
until curl -k -s -I https://${VCENTER_IP}/sdk | grep -iq "server: envoy"; do
    printf '.'
    sleep 10
done
echo -e "\n[OK] API Gateway is up!"

# 6. Stabilization Buffer
echo "[6/7] Allowing 60s for VPXD services to initialize..."
sleep 60

# 7. Re-adopt & Sync
echo "[7/7] Re-establishing Datacenter, Cluster, and Host connection..."

terraform import \
  -var="vcenter_password=$VCENTER_PASSWORD" \
  -var="vcenter_static_ip=$VCENTER_IP" \
  -var="distro_path=$DISTRO_PATH" \
  -var="vcsa_deploy_bin=$VCSA_DEPLOY_BIN" \
  -var="ovftool_bin=$OVFTOOL_BIN" \
  vsphere_datacenter.dc /Lab-Datacenter 2>/dev/null || echo "Proceeding..."

terraform apply \
  -var="vcenter_password=$VCENTER_PASSWORD" \
  -var="vcenter_static_ip=$VCENTER_IP" \
  -var="esxi_host=$ESXI_HOST" \
  -var="esxi_password=$ESXI_PASSWORD" \
  -var="datastore_name=$DATASTORE_NAME" \
  -var="ova_path=$OVA_PATH" \
  -var="gateway=$GATEWAY" \
  -var="distro_path=$DISTRO_PATH" \
  -var="vcsa_deploy_bin=$VCSA_DEPLOY_BIN" \
  -var="ovftool_bin=$OVFTOOL_BIN" \
  -auto-approve

echo "----------------------------------------------------------"
echo "Rebuild Complete! Your Lab is back online."
echo "----------------------------------------------------------"