output "resource_group" {
  description = "Resource group that holds the whole lab."
  value       = azurerm_resource_group.lab.name
}

output "vm_name" {
  description = "Name of the target VM."
  value       = azurerm_linux_virtual_machine.target.name
}

output "vm_public_ip" {
  description = "Public IP address of the target VM."
  value       = azurerm_public_ip.vm.ip_address
}

output "ssh_command" {
  description = "Command to connect to the VM."
  value       = "ssh -i ${trimsuffix(var.ssh_public_key_path, ".pub")} ${var.admin_username}@${azurerm_public_ip.vm.ip_address}"
}

output "workspace_name" {
  description = "Log Analytics workspace that Sentinel runs on."
  value       = azurerm_log_analytics_workspace.lab.name
}
