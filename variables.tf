variable "vcenter_static_ip" { 
  type = string 
}

variable "vcenter_user" { 
  type    = string
  default = "administrator@vsphere.local" 
}

variable "vcenter_password" { 
  type      = string
  sensitive = true 
}

variable "esxi_host" { 
  type = string 
}

variable "esxi_user" { 
  type    = string
  default = "root" 
}

variable "esxi_password" { 
  type      = string
  sensitive = true 
}

variable "datacenter_name" { 
  type    = string
  default = "Lab-Datacenter" 
}

variable "cluster_name" { 
  type    = string
  default = "Lab-Cluster" 
}

variable "datastore_name" { 
  type = string 
}

variable "network_name" { 
  type    = string
  default = "VM Network" 
}

variable "ova_path" { 
  type = string 
}

variable "gateway" { 
  type = string 
}

variable "resource_pool" { 
  type    = string
  default = "Resources" 
}

terraform {
  required_providers {
    time = {
      source  = "hashicorp/time"
      version = "0.9.1"
    }
  }
}

variable "distro_path" {
  type        = string
  description = "Base path to the vmware-distros folder"
}

variable "vcsa_deploy_bin" {
  type        = string
  description = "Full path to the vcsa-deploy binary"
}

variable "ovftool_bin" {
  type        = string
  description = "Full path to the ovftool binary"
}