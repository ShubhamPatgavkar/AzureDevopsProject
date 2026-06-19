# ══════════════════════════════════════════════
# AKS Cluster Identity → Network Contributor
# (Needed for CNI Overlay to manage subnet)
# ══════════════════════════════════════════════
resource "azurerm_role_assignment" "aks_network_contributor" {
  scope                = var.vnet_subnet_id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}

# ══════════════════════════════════════════════
# Kubelet Identity → ACR Pull
# (Pods can pull images from ACR)
# ══════════════════════════════════════════════
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

# ══════════════════════════════════════════════
# NO dns_contributor — "System" DNS is managed by Azure
# NO kv_secrets_user for kubelet — backend workload identity handles KV
# ══════════════════════════════════════════════