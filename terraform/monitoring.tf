resource "azurerm_log_analytics_workspace" "lab" {
  name                = "${var.name}-law"
  location            = var.sentinel_location
  resource_group_name = azurerm_resource_group.lab.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 1
}

resource "azurerm_virtual_machine_extension" "ama" {
  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = azurerm_linux_virtual_machine.target.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.6"
  auto_upgrade_minor_version = true
}

resource "azurerm_monitor_data_collection_rule" "syslog" {
  name                = "${var.name}-dcr"
  location            = azurerm_log_analytics_workspace.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  kind                = "Linux"

  data_sources {
    syslog {
      name           = "auth-logs"
      streams        = ["Microsoft-Syslog"]
      facility_names = ["auth", "authpriv"]
      log_levels     = ["Info", "Notice", "Warning", "Error", "Critical", "Alert", "Emergency"]
    }
  }

  destinations {
    log_analytics {
      name                  = "workspace"
      workspace_resource_id = azurerm_log_analytics_workspace.lab.id
    }
  }

  data_flow {
    streams      = ["Microsoft-Syslog"]
    destinations = ["workspace"]
  }
}

resource "azurerm_monitor_data_collection_rule_association" "syslog" {
  name                    = "${var.name}-dcr-association"
  target_resource_id      = azurerm_linux_virtual_machine.target.id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.syslog.id
}
