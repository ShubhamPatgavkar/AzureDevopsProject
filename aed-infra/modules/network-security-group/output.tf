output "nsg_ids" {
  description = "Map of NSG keys to their IDs"
  value       = { for k, v in azurerm_network_security_group.this : k => v.id }
}

output "nsg_names" {
  description = "Map of NSG keys to their names"
  value       = { for k, v in azurerm_network_security_group.this : k => v.name }
}