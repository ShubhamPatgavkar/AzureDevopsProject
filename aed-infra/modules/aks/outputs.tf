output "cluster_id" {
  description = "AKS cluster ID"
  value       = azurerm_kubernetes_cluster.main.id
}

output "cluster_name" {
  description = "AKS cluster name"
  value       = azurerm_kubernetes_cluster.main.name
}

output "cluster_fqdn" {
  description = "Public FQDN of AKS API server"
  value       = azurerm_kubernetes_cluster.main.fqdn
}

output "cluster_identity_principal_id" {
  description = "AKS cluster UserAssigned identity principal ID"
  value       = azurerm_user_assigned_identity.aks.principal_id
}

output "kubelet_identity_object_id" {
  description = "Kubelet managed identity object ID"
  value       = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

output "kubelet_identity_client_id" {
  description = "Kubelet managed identity client ID"
  value       = azurerm_kubernetes_cluster.main.kubelet_identity[0].client_id
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL for workload identity federation"
  value       = azurerm_kubernetes_cluster.main.oidc_issuer_url
}

output "node_resource_group" {
  description = "Name of the auto-created node resource group"
  value       = azurerm_kubernetes_cluster.main.node_resource_group
}

output "kube_config_raw" {
  description = "Raw kubeconfig (sensitive)"
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
}

output "kube_admin_config_raw" {
  description = "Raw admin kubeconfig (sensitive)"
  value       = azurerm_kubernetes_cluster.main.kube_admin_config_raw
  sensitive   = true
}

output "backend_workload_identity_client_id" {
  description = "Client ID — pass this to Helm for ServiceAccount annotation"
  value       = azurerm_user_assigned_identity.backend_workload.client_id
}

output "backend_workload_identity_principal_id" {
  description = "Principal ID of backend workload identity"
  value       = azurerm_user_assigned_identity.backend_workload.principal_id
}