# 🚀 VMware vCenter Rebuild & Terraform Sync

This project automates the destruction and redeployment of a VMware vCenter Server Appliance (VCSA) while maintaining a clean Terraform state. It is designed to be 100% portable, keeping heavy VMware binaries outside of the repository.

## 🛠️ Setup

### Prerequisites
- Terraform 1.0+ with vSphere provider (2.0+)
- VMware vCenter OVA file in `images/` directory
- ESXi host with SSH enabled
- vSphere credentials

### Configuration Steps

1. **Clone the Repository**:
   ```bash
   git clone <your-repo-url>
   cd vcenter
   ```

2. **Configure Environment Variables**:
   Copy the template and fill in your specific lab details:
   ```bash
   cp .env.example .env
   nano .env
   ```
   Set paths to:
   - `DISTRO_PATH`: Location of VMware binaries (optional for Terraform approach)
   - `OVA_PATH`: Full path to VCSA OVA file
   - vCenter and ESXi credentials

3. **Configure Terraform Variables**:
   Copy the example and customize for your environment:
   ```bash
   cp variables.tf variables.tf.backup  # optional backup
   nano terraform.tfvars
   ```
   Key settings:
   - `static_ip`: IP address for vCenter appliance (format: `192.168.0.150`)
   - `static_ip_cidr`: CIDR notation (format: `192.168.0.150/24`)
   - `gateway`: Network gateway IP
   - `ova_path`: Path to VCSA OVA (must exist in datastore)
   - ESXi connection details

4. **Prepare VCSA Configuration (Optional)**:
   If using the bash rebuild script instead of Terraform:
   - Run the VMware VCSA UI Installer
   - On the final "Ready to complete" screen, click "Export Configuration"
   - Save as `vcenter_config.json` in this directory
   - Copy the template for safe version control: `cp vcenter_config.json.example vcenter_config.json.example`
   - Ensure OVA path matches your `$OVA_PATH` in `.env`

🏃 Usage

### Option 1: Terraform Deployment (Recommended)
Deploy vCenter directly using Terraform:

```bash
terraform init
terraform plan
terraform apply
```

This uses the vSphere provider to deploy the OVA with vApp properties configured via Terraform.

### Option 2: Bash Script with VCSA CLI Installer
For integration with VCSA CLI tools, use the rebuild script:

```bash
chmod +x rebuild_vcenter.sh
./rebuild_vcenter.sh
```

**What the script does:**
1. **Guaranteed Shutdown**: Attempts graceful shutdown via VAMI API. Falls back to forced power-off via ESXi SSH if unresponsive.
2. **Cleanup**: Removes existing vCenter/Datacenter/Cluster objects from Terraform state.
3. **Deploy**: Runs VCSA CLI installer using external binaries and `vcenter_config.json`.
4. **Import**: Re-attaches newly deployed vCenter objects to Terraform state.

🛠️ Troubleshooting
1. SSH Connection Refused
If the script fails to shut down the VM via ESXi, ensure:

SSH is enabled on the ESXi host.

Your ESXI_PASSWORD in .env is correct.

2. VAMI API Timeout
The script attempts to shut down the appliance via the API first. If the appliance is already crashed or the services are stopped, this step will timeout. The script is designed to fail over to the ESXi SSH power-off command automatically.

3. "Resource Already Exists" during Import
Verify that the names in your variables.tf (e.g., Lab-Datacenter) match the actual names created in the vCenter inventory within vcenter_config.json.

4. Binary Permission Errors
The script attempts to chmod +x the binaries. If it fails, ensure the filesystem where your DISTRO_PATH is located is not mounted with noexec (common on some external USB drives).

🔒 Security & Git

The following files are excluded from version control via `.gitignore` to protect sensitive lab data:

### Excluded (Do NOT commit):
- `.env` - Shell environment variables with credentials
- `terraform.tfvars` - Terraform variables with passwords and IPs
- `vcenter_config.json` - Plain-text passwords and configuration
- `*.tfstate` - Terraform state files with deployment metadata
- `terraform.tfstate.*` - Numbered state backups
- `*.bak`, `*.tmp`, `*.swp`, `*~` - Temporary and backup files
- `.terraform/` - Provider binaries and cache
- `.terraform.lock.hcl` - Locked provider versions
- `*.ova`, `*.iso` - Large appliance images

### Safe to Commit (Templates):
- `.env.example` - Template for environment variables
- `vcenter_config.json.example` - Template for VCSA configuration
- `variables.tf` - Terraform variable declarations (without values)
- Terraform code files (`.tf`)

**Best Practice**: Always commit example/template files so users know what to configure. Never commit files with actual credentials or secrets.