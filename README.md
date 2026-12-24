# Assas

**A Microsoft Sentinel detection lab: detecting SSH brute force on Linux with KQL.**

Assas (عسّاس, Arabic for "night watchman") follows one attack through a SOC: the login attempts, the logs they leave, the rule that catches them, and the incident the analyst receives.

It is a detection lab, not a security tool: you build it, attack it, watch the detection work, then delete it. It is made for anyone interested in SOC work, especially students and junior analysts who want to see how these steps connect.

It is also a template. The path from the VM to the incident is already there, so you can add your own rules to it. It currently has three detection rules, and I plan to add more.

> **Status:** The lab was deployed with Terraform on 24 December 2026, and all three rules raised incidents from real attacks run against it. The screenshots below come from an earlier version that I built by hand.

## How it works

```mermaid
flowchart LR
    A[Attacker PC] -->|30 SSH attempts| B[Ubuntu VM]
    B --> C[Azure Monitor Agent]
    C -->|auth logs only| D[Log Analytics]
    D --> E[Sentinel rule in KQL]
    E --> F[Incident]
```

Each rule runs every 5 minutes, looks at the last 15 minutes, and raises an alert when one IP address crosses a threshold. All three map to MITRE ATT&CK technique [T1110 (Brute Force)](https://attack.mitre.org/techniques/T1110/). Rule 3 also maps to [T1078 (Valid Accounts)](https://attack.mitre.org/techniques/T1078/).

## Detection rules

| Rule | What it catches | Log line | Threshold | Severity |
|---|---|---|---|---|
| Invalid user brute force | Login attempts with usernames that do not exist | `Invalid user <name> from <ip>` | 10 per IP | Medium |
| Password brute force | Failed passwords, whether the account exists or not | `Failed password for <name> from <ip>` | 5 per IP | Medium |
| Successful login after brute force | An IP with many failures and at least one successful login | `Failed password` and `Accepted` | 5 fails + 1 success per IP | High |

The second rule matters because an attacker often targets an account that exists, such as `root`, which the first rule never sees. The third is the one that counts: a brute force that fails is noise, a brute force that succeeds is an intrusion. It reads both the `Failed password` and the `Accepted` lines, counts each per IP, and only fires when the same address did both within 15 minutes. It does not check that the failures came before the success, or that both concern the same account. Its output lists the accounts that failed (`ComptesVises`) and the accounts that logged in (`ComptesConnectes`), so the analyst can compare them. A normal login (no failures) and a failed-only attack (no success) are both ignored.

## Results

Results of the Terraform version, on 24 December 2026:

| Rule | Attack started (UTC) | Incident created (UTC) | Delay |
|---|---|---|---|
| Invalid user brute force | 10:53:25 (first log line) | 11:01:41 | 8 min 16 s |
| Password brute force | 11:27:11 | 11:36:47 | 9 min 36 s |
| Successful login after brute force | 11:27:11 | 11:36:47 | 9 min 36 s |

Every attempt was logged: 30 out of 30 for the first attack, then 12 failed passwords out of 12 and 1 successful login for the second. Each delay comes from a single test, so it is not an average. The version I built by hand took 6 min 25 s for the first rule.

Each rule raised three alerts for one attack, because its 15-minute windows overlap. Grouping should turn them into one incident per rule. It did for rules 1 and 3, but rule 2 ended up with two incidents. I suspect Microsoft Defender's own alert correlation, so the rule descriptions now start with the `#DONT_CORR#` tag, which excludes them from it. This fix has not been tested yet.

**An incident from the version built by hand**

![Incident in Microsoft Defender](docs/screenshots/05-incident.png)

<details>
<summary>More screenshots</summary>

**The attack: 30 logins refused by the server**

![Attack](docs/screenshots/01-attack.png)

**The raw logs in Log Analytics**

![Raw logs](docs/screenshots/02-raw-logs.png)

**The detection query: the logs of both attacks become one row** (taken before the `ProcessName` filter was added)

![Detection query](docs/screenshots/03-detection-query.png)

The first version of the query used `parse`, which reads the message from the left. A crafted username such as `x from 8.8.8.8 port 22` could make it report the wrong IP address. The current version reads the address from the end of the message, which the attacker does not control.

**The first version of the test: 10 normal lines and 10 crafted ones, one row with the real IP address**

![Query test](docs/screenshots/06-test-query.png)

The current test is stricter: every crafted line claims the same fake IP address, some lines come from another process, and it ends with a PASS / FAIL verdict.

**Alert grouping, which avoids one incident per rule run**

![Alert grouping](docs/screenshots/04-alert-grouping.png)

</details>

## Repository

| Path | Content |
|---|---|
| [`detection/ssh_brute_force.kql`](detection/ssh_brute_force.kql) | Invalid-user brute force query |
| [`detection/ssh_password_brute_force.kql`](detection/ssh_password_brute_force.kql) | Password brute force query |
| [`detection/ssh_login_after_brute_force.kql`](detection/ssh_login_after_brute_force.kql) | Successful login after brute force (High severity) |
| `detection/test*.kql` | One test per rule; each ends with a PASS / FAIL verdict |
| [`attack/attack.sh`](attack/attack.sh) | Invalid-user attack (rule 1) |
| [`attack/attack_password.sh`](attack/attack_password.sh) | Password attack (rules 2 and 3) |
| [`terraform/`](terraform) | The lab as code |
| [`docs/terraform.md`](docs/terraform.md) | What each Terraform file does, and why |

## Deploy it

You need an Azure subscription where you can create resources, [Terraform](https://developer.hashicorp.com/terraform/install) 1.5 or later, the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) and an SSH key.

The commands below are for **bash**. If you use another shell, run `bash` first.

**1. Create a key for the lab, if you do not have one**

```bash
ssh-keygen -t ed25519 -f ~/.ssh/soc_lab -C "soc-lab"
```

**2. Sign in and choose the subscription**

```bash
az login
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
```

**3. Set your variables**

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
curl -4 -s ifconfig.me
```

Put the address printed by the last command in `my_ip`. Check the two regions as well: Sentinel is not available everywhere, and student subscriptions only allow some regions. To see yours:

```bash
az policy assignment list --query "[].parameters.listOfAllowedLocations.value" -o json
```

**4. Deploy**

```bash
terraform init
terraform plan
terraform apply
```

Read the plan before you type `yes`.

## Test it

Wait about 10 minutes after the deployment so the agent can start. Then, from the `terraform` folder:

```bash
bash ../attack/attack.sh "$(terraform output -raw vm_public_ip)"
```

`Permission denied (publickey)` is the expected answer: the server refuses the login and logs it. The incident should appear in Sentinel, in the [Defender portal](https://security.microsoft.com) or the Azure portal, after 5 to 15 minutes.

To check that the logs arrive, run this in the workspace:

```kql
Syslog
| where TimeGenerated > ago(1h)
| where SyslogMessage startswith "Invalid user"
| project TimeGenerated, Computer, Facility, SyslogMessage
```

Only run the script against a VM that belongs to you.

## Add your own rule

1. **Choose what to detect.** Pick one technique from [MITRE ATT&CK](https://attack.mitre.org/) and find the log line it leaves on the VM.
2. **Check that the log is collected.** The lab only collects `auth` and `authpriv`. If your log uses another facility, add it to `facility_names` in [`terraform/monitoring.tf`](terraform/monitoring.tf).
3. **Write the query** in a new `.kql` file in `detection/`, and run it on your logs first.
4. **Create the rule.** In [`terraform/sentinel.tf`](terraform/sentinel.tf), copy the `azurerm_sentinel_alert_rule_scheduled` block. Change the resource name, `name`, `display_name`, `description`, the tactic and technique, and the path to your query. The columns in `entity_mapping` must exist in your query.
5. **Test it.** Simulate the attack on your own VM, then try to fool the rule. [`detection/test.kql`](detection/test.kql) shows how I do it with crafted log lines.

## Rules 2 and 3: password attacks

Rules 2 and 3 watch `Failed password` and `Accepted` lines. The lab VM accepts
SSH keys only (`disable_password_authentication = true`). By default it writes an
`Accepted publickey` line at each login, but no `Failed password` line, and both
rules need those. To exercise them you enable password authentication for the
test, then turn it off again.

**1. Enable password auth and set a lab password** (run on the VM, or over SSH):

```bash
sudo bash -c 'grep -rl PasswordAuthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ | xargs sed -i "s/^#\?PasswordAuthentication.*/PasswordAuthentication yes/"'
sudo systemctl restart ssh
echo 'assas-user:LabPenTest2026' | sudo chpasswd
```

**2. Run the password attack** from your PC (needs `hydra`):

```bash
# failed passwords only -> rule 2
bash attack/attack_password.sh "$(terraform -chdir=terraform output -raw vm_public_ip)"

# failed then successful -> rules 2 and 3
bash attack/attack_password.sh "$(terraform -chdir=terraform output -raw vm_public_ip)" LabPenTest2026
```

**3. Turn password auth back off** when you are done. This is the point of the
lab, so do not skip it:

```bash
sudo bash -c 'grep -rl PasswordAuthentication /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ | xargs sed -i "s/^#\?PasswordAuthentication.*/PasswordAuthentication no/"'
sudo systemctl restart ssh
```

Password authentication on a VM exposed to the internet is exactly what this lab
teaches you to avoid. It stays on only for the few minutes of the test, and the
firewall still limits SSH to your own IP.

## Cost and cleanup

The VM, its disk, its public IP address and the logs can all be billed. Sentinel has a 31-day free trial on new workspaces, and the workspace is capped at 1 GB of logs per day. Delete everything when you are done:

```bash
terraform destroy
```

## Limitations

- Assas detects the attack but does not block it.
- It covers SSH brute force on one machine. Other techniques are not detected yet.
- A slow attack, or one spread across several IP addresses, stays under the threshold.
- It detects but does not block. Blocking is the next step, with a Logic Apps playbook.
- Rules 2 and 3 undercount several attempts made in one SSH connection. With Ubuntu's default configuration, rsyslog merges identical lines into `message repeated N times: [ Failed password ...`, and these rules only read lines that start with `Failed password`. For example, 24 passwords sent over 4 connections leave only 4 lines they can count, which is under the threshold.
- The `ProcessName == "sshd"` filter is not a strong protection. Any user already on the VM can write lines under that name (`logger -p auth.info -t sshd "..."`) and make the three rules report a fake IP address.
- Rule 3 does not check the order of the events or the account. A user who mistypes a password 5 times and then logs in can trigger it, and so can two people behind the same IP address.
- A misconfigured script that keeps trying an old username could trigger rule 1. The `Comptes` column (number of different accounts) helps tell a real attack from that.
