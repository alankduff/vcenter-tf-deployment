resource "null_resource" "deploy_vcenter" {
  # These values are captured and stored in the Terraform state during 'apply'.
  # This allows the 'destroy' provisioner to access them later, even if 
  # variables in terraform.tfvars have changed.
  triggers = {
    esxi_host     = var.esxi_host
    esxi_user     = var.esxi_user
    esxi_password = var.esxi_password
  }

# --- INSTALLATION LOGIC (Cleaned for External Storage) ---
provisioner "local-exec" {
    command = <<EOT
      # 1. Ensure the binary is executable
      chmod +x ${var.vcsa_deploy_bin}
      
      # 2. Run the installer with the explicit OVA path override
      ${var.vcsa_deploy_bin} install \
        --accept-eula \
        --no-ssl-certificate-verification \
        --acknowledge-ceip \
        vcenter_config.json
    EOT
  }

#   provisioner "local-exec" {
#     command = <<EOT
#       # 1. The binaries are already chmod'd by our bash script, 
#       # but we'll keep this as a safety measure using the direct variable.
#       chmod +x ${var.vcsa_deploy_bin}
      
#       # 2. Execute the VCSA deployment using the direct path to the installer
#       ${var.vcsa_deploy_bin} install \
#         --accept-eula \
#         --no-ssl-certificate-verification \
#         --acknowledge-ceip \
#         vcenter_config.json
#     EOT
#   }




  # --- CLEANUP LOGIC (Runs on 'terraform destroy') ---
  provisioner "local-exec" {
    when    = destroy
    command = <<EOT
      echo "Powering off and deleting vCenter VM from ESXi..."
      # Use ovftool to reach into the ESXi host and wipe the VM.
      # We reference 'self.triggers' because 'var' is not accessible during destroy.
      ./tools/lin64-ovftool/ovftool --powerOffSource --noSSLVerify \
        "vi://${self.triggers.esxi_user}:${self.triggers.esxi_password}@${self.triggers.esxi_host}/vcenter" || true
    EOT
  }
}

resource "time_sleep" "wait_for_vcenter_api" {
  depends_on = [null_resource.deploy_vcenter]

  # 120 seconds is usually enough for the SOAP API to stabilize
  create_duration = "120s"
}
