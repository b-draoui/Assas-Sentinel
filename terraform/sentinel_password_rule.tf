resource "azurerm_sentinel_alert_rule_scheduled" "ssh_password_brute_force" {
  name                       = "assas-ssh-password-brute-force"
  display_name               = "Assas - SSH password brute force"
  description                = "#DONT_CORR# Detects 5 or more failed SSH password attempts from a single IP within 15 minutes, whether the account exists or not."
  log_analytics_workspace_id = azurerm_sentinel_log_analytics_workspace_onboarding.lab.workspace_id
  severity                   = "Medium"
  tactics                    = ["CredentialAccess"]
  techniques                 = ["T1110"]

  query             = file("${path.module}/../detection/ssh_password_brute_force.kql")
  query_frequency   = "PT5M"
  query_period      = "PT15M"
  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  event_grouping {
    aggregation_method = "SingleAlert"
  }

  entity_mapping {
    entity_type = "IP"
    field_mapping {
      identifier  = "Address"
      column_name = "IP"
    }
  }

  entity_mapping {
    entity_type = "Host"
    field_mapping {
      identifier  = "HostName"
      column_name = "Computer"
    }
  }

  incident {
    create_incident_enabled = true
    grouping {
      enabled                 = true
      lookback_duration       = "PT1H"
      reopen_closed_incidents = false
      entity_matching_method  = "AllEntities"
    }
  }
}
