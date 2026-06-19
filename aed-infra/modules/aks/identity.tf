resource "azurerm_user_assigned_identity" "aks" {
  name                = "id-${var.cluster_name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# =============================================================
# AKS Role Assignments — For App Pipeline Deployments
# =============================================================

resource "azurerm_role_assignment" "ado_aks_cluster_user" {
  description          = "Allow ADO pipeline to get AKS credentials"
  scope                = azurerm_kubernetes_cluster.main.id
  role_definition_name = "Azure Kubernetes Service Cluster User Role"
  principal_id         = var.ado_wif_principal_id

  lifecycle {
    ignore_changes = [name]
  }
}

resource "azurerm_role_assignment" "ado_aks_rbac_admin" {
  description          = "Allow ADO pipeline to deploy via kubectl/helm"
  scope                = azurerm_kubernetes_cluster.main.id
  role_definition_name = "Azure Kubernetes Service RBAC Cluster Admin"
  principal_id         = var.ado_wif_principal_id

  lifecycle {
    ignore_changes = [name]
  }
}