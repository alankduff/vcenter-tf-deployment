provider "vsphere" {
  user                 = var.vcenter_user
  password             = var.vcenter_password
  vsphere_server       = var.vcenter_static_ip
  allow_unverified_ssl = true
}

# 1. The Datacenter
resource "vsphere_datacenter" "dc" {
  name       = var.datacenter_name
  depends_on = [time_sleep.wait_for_vcenter_api]
}

# 2. The Inventory Sync Timer 
resource "time_sleep" "wait_for_inventory_sync" {
  depends_on      = [vsphere_datacenter.dc]
  create_duration = "60s" 
}

# Fetch the host thumbprint dynamically 
data "vsphere_host_thumbprint" "esxi_thumbprint" {
  address  = var.esxi_host # Restored variable
  insecure = true
}

# 3. The ESXi Host
resource "vsphere_host" "esxi_host" {
  hostname   = var.esxi_host     # Restored variable
  username   = var.esxi_user     # Restored variable
  password   = var.esxi_password # Restored variable
  
  # The fix that matters: Use the MOID reference
  datacenter = vsphere_datacenter.dc.moid 
  thumbprint = data.vsphere_host_thumbprint.esxi_thumbprint.id
  
  force      = true
  depends_on = [time_sleep.wait_for_inventory_sync]

  lifecycle {
    ignore_changes = [
      cluster,
      services,
    ]
  }
}

# 4. The Compute Cluster
resource "vsphere_compute_cluster" "cluster" {
  name            = var.cluster_name # Restored variable
  datacenter_id   = vsphere_datacenter.dc.moid
  host_system_ids = [vsphere_host.esxi_host.id]

  drs_enabled          = true
  drs_automation_level = "fullyAutomated"
  ha_enabled           = true

  depends_on = [vsphere_host.esxi_host]
}