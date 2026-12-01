# RHEL 9 Fleet Management with AWS Systems Manager: No SSH, No Public IPs

Two RHEL 9 servers (from the STIG golden AMI) in a private subnet with **no public IP, no SSH key pair and zero inbound security-group rules**, managed only through AWS Systems Manager.

> Part of a cloud security portfolio: [Golden AMI](https://github.com/fabronhkelly-web/rhel9-golden-ami-pipeline) · [SSM fleet](https://github.com/fabronhkelly-web/aws-ssm-fleet-management) · [Auto-remediation](https://github.com/fabronhkelly-web/aws-security-auto-remediation) · [Backup & DR](https://github.com/fabronhkelly-web/aws-backup-dr-vault-lock) · [Landing zone](https://github.com/fabronhkelly-web/aws-landing-zone-nist) · [RHEL 9 STIG](https://github.com/fabronhkelly-web/rhel9-stig-hardening) · [Ansible](https://github.com/fabronhkelly-web/rhel9-ansible-project) · [IdM](https://github.com/fabronhkelly-web/rhel9-idm-lab)

## What it demonstrates
| Capability | Implementation | NIST 800-53 |
|---|---|---|
| Keyless, logged admin access | Session Manager; every session to S3 + CloudWatch | AC-17, AU-2, AU-12 |
| Private management path | VPC interface endpoints for ssm / ssmmessages / ec2messages | SC-7 |
| Patch compliance | Patch baseline (Critical/Important security), weekly maintenance window, **one server at a time** | SI-2 |
| Desired state + drift remediation | State Manager runs an Ansible baseline every 30 min | CM-2, CM-6 |
| Software inventory | Inventory association | CM-8 |

## Results
Run on December 1, 2026 (us-east-1). Two `t3.small` servers launched from the STIG golden AMI `ami-081ea8b8b16ea9899` (RHEL 9.9), 35 resources from one `terraform apply` in about 4 minutes.

| Claim | Evidence | Result |
|---|---|---|
| No way in except Systems Manager | `describe-instances`, security group rules | **No public IP, no key pair, zero inbound rules** (`[]`) on both servers |
| Both servers managed over private endpoints | `describe-instance-information`, Fleet Manager | **Online**, RHEL 9.9, SSM Agent 3.3.5828.0 |
| Keyless admin access | `aws ssm start-session` | Logged in as `ssm-user`; SELinux **Enforcing** from the golden image |
| Every session recorded | CloudWatch `/ssm/session-logs` + S3 `session-logs/` | Full replay of who connected, what was typed and what came back |
| Desired state applied | State Manager association | **Success** on 2 of 2 servers, all associations **COMPLIANT** |
| Drift remediated automatically | Deleted `/etc/motd.d/fleet-managed`, stopped `chronyd`, triggered the association | File restored and `chronyd` **active** again with nobody logging in |
| Patch compliance | `AWS-RunPatchBaseline` scan, then install | Scan found **8 missing** (7 Critical kernel 5.14.0-741.29.1 packages, 1 Important); rolling install one server at a time with reboot; **0 missing, 0 failed** on both; Patch Manager **100% compliant** |
| Weekly patching | Maintenance window | `cron(0 3 ? * SUN *)`, enabled, max concurrency 1, max errors 1 |
| Software inventory | Fleet Manager → Inventory | `openssl 3.5.9-1.el9_9` found on each server without logging in |

**Note on sshd:** `ss -tlnp` shows sshd listening on port 22 *inside* the server. It is unreachable: there is no public IP, the security group has no inbound rules and no key pair exists. Stopping sshd entirely would be a further hardening step in the Ansible baseline.

**Note on Amazon Inspector:** Inspector (enabled in the golden AMI project) automatically added four `Inspector*-do-not-delete` State Manager associations to these servers, so the fleet was also CVE-scanned from first boot with no extra configuration.

### Evidence
| | |
|---|---|
| Terraform plan (35 to add, golden AMI) | ![plan](docs/screenshots/01-terraform-plan.png) |
| Apply outputs | ![apply](docs/screenshots/02-apply-outputs.png) |
| No public IP, no key, no inbound rules | ![no inbound](docs/screenshots/03-no-public-ip-no-key-no-inbound.png) |
| Both servers Online (CLI) | ![online cli](docs/screenshots/04a-ssm-online-cli.png) |
| Fleet Manager | ![fleet manager](docs/screenshots/04-fleet-manager-online.png) |
| Session Manager shell | ![session](docs/screenshots/05-session-manager-shell.png) |
| Session transcript in CloudWatch | ![transcript](docs/screenshots/06-session-transcript.png) |
| Session replayed from the audit log | ![replay](docs/screenshots/06b-session-replay-cli.png) |
| Session transcript in S3 | ![s3](docs/screenshots/06c-session-log-in-s3.png) |
| State Manager compliant | ![state manager](docs/screenshots/07-state-manager-compliant.png) |
| All associations (ours + Inspector) | ![associations](docs/screenshots/07b-associations.png) |
| Drift introduced | ![drift](docs/screenshots/08-drift-introduced.png) |
| Drift auto-remediated | ![fixed](docs/screenshots/09-drift-auto-remediated.png) |
| Patch scan | ![scan](docs/screenshots/10-patch-scan.png) |
| Missing patches | ![missing](docs/screenshots/10b-missing-patches.png) |
| Rolling install in progress | ![rolling](docs/screenshots/11a-rolling-in-progress.png) |
| Both servers patched | ![patched](docs/screenshots/11-patched-rolling.png) |
| Patched + weekly window | ![window](docs/screenshots/11b-patched-and-window.png) |
| Patch Manager compliance | ![compliance](docs/screenshots/12-patch-compliance.png) |
| Inventory | ![inventory](docs/screenshots/13-inventory.png) |

## Run it
```
terraform -chdir=terraform init
terraform -chdir=terraform plan -out tfplan
terraform -chdir=terraform apply tfplan
aws ssm start-session --target <instance-id>
```
Teardown: `scripts/teardown.ps1`. Set `use_golden_ami=false` to run without the golden AMI project.

## Issues hit and fixes
| Issue | Cause | Fix |
|---|---|---|
| `ami_used` output would fail with *Output refers to sensitive values* (caught in code review before the first plan, after hitting the same error in the golden AMI project) | AWS provider v5 marks every `aws_ssm_parameter` value as sensitive, and the AMI ID is read from `/golden-ami/rhel9-stig/latest` | Wrapped the value in `nonsensitive()`: an AMI ID is not a secret, and the output is evidence that the fleet launched from the golden image |
