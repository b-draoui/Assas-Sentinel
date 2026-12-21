# How the Terraform code works

Terraform reads the `.tf` files, compares them with what exists in Azure, and creates what is missing. The order of the files does not matter: Terraform finds the order from the references between resources.

## versions.tf

| Code | Meaning |
|---|---|
| `required_providers` | Downloads `azurerm`, the plugin that talks to Azure. `~> 4.14` accepts 4.14 and later 4.x versions, but not 5.0. |
| `prevent_deletion_if_contains_resources = false` | Sentinel adds its own object to the resource group. Without this line, `destroy` could refuse to delete the group. |
| `permanently_delete_on_destroy = true` | Azure normally keeps a deleted workspace for 14 days. This deletes it at once, so the lab can be rebuilt under the same name. |

The subscription ID is not in the code. Terraform reads it from the `ARM_SUBSCRIPTION_ID` environment variable.

## variables.tf

These are the settings you can change without touching the rest. `my_ip` has no default value, so nobody can open SSH to the whole internet by accident. Its `validation` block refuses anything that is not a single IPv4 address.

There are two regions because Sentinel was not available in the region of my VM. The VM can stay in one region and send its logs to a workspace in another.

## main.tf: the target

| Resource | Role |
|---|---|
| `azurerm_resource_group` | The folder that holds the whole lab |
| `azurerm_virtual_network`, `azurerm_subnet` | The private network of the VM |
| `azurerm_public_ip` | The address the attack is aimed at |
| `azurerm_network_security_group` | The firewall. One rule: port 22, from your IP only (`/32` means exactly one address) |
| `azurerm_network_interface` | The network card, which joins the VM, the subnet and the public IP |
| `azurerm_network_interface_security_group_association` | Applies the firewall to that network card |
| `azurerm_linux_virtual_machine` | The Ubuntu 24.04 server |

In the VM, `disable_password_authentication = true` allows SSH keys only. The `identity` block gives the VM an identity in Azure, which the agent uses to authenticate without a stored password. `depends_on` makes Terraform attach the firewall before it creates the VM.

## monitoring.tf: from the VM to the database

| Resource | Role |
|---|---|
| `azurerm_log_analytics_workspace` | The database for the logs. `daily_quota_gb = 1` limits the cost if something goes wrong. |
| `azurerm_virtual_machine_extension` | Installs the Azure Monitor Agent on the VM |
| `azurerm_monitor_data_collection_rule` | Says which logs to collect and where to send them |
| `azurerm_monitor_data_collection_rule_association` | Applies that rule to the VM. Without it, the agent runs but sends no Syslog data. |

The data collection rule has three parts: `data_sources` (what to read), `destinations` (where to write) and `data_flow` (what goes where). It reads only `auth` and `authpriv`, starting at the `Info` level, because SSH reports an invalid user as an information message. The rule must be in the same region as the workspace.

## sentinel.tf: the detection

`azurerm_sentinel_log_analytics_workspace_onboarding` turns Sentinel on for the workspace. `azurerm_sentinel_alert_rule_scheduled` creates the rule.

| Code | Meaning |
|---|---|
| `file(".../ssh_brute_force.kql")` | Loads the query from its own file, so there is only one copy of it |
| `PT5M`, `PT15M`, `PT1H` | ISO 8601 durations: 5 minutes, 15 minutes, 1 hour |
| `trigger_threshold = 0` | Any row returned raises an alert. The query already filters at 10 attempts. |
| `entity_mapping` | Tells Sentinel that `IP` is an address and `Computer` is a machine |
| `grouping` | Puts alerts with the same IP and machine, within one hour, into one incident |

Two runs of the rule overlap, so the same attack is seen several times. Grouping removes these duplicates. It does not reduce false positives.

## outputs.tf

Values printed after `apply`, such as the VM's IP address and the SSH command. `terraform output -raw vm_public_ip` prints one of them, ready to use in a script.

## Files that must stay private

`terraform.tfstate` records everything Terraform created, including IDs and IP addresses. `terraform.tfvars` contains your IP address. Both are in `.gitignore`. The `.terraform.lock.hcl` file, on the other hand, should be committed: it pins the exact provider version.
