# ---------- Session Manager: who connected, when, and every command they typed ----------
# This document name is special: it holds the account's Session Manager preferences.
resource "aws_ssm_document" "session_prefs" {
  name            = "SSM-SessionManagerRunShell"
  document_type   = "Session"
  document_format = "JSON"
  content = jsonencode({
    schemaVersion = "1.0"
    description   = "Session Manager preferences: log every session to S3 and CloudWatch"
    sessionType   = "Standard_Stream"
    inputs = {
      s3BucketName                = aws_s3_bucket.fleet.id
      s3KeyPrefix                 = "session-logs"
      s3EncryptionEnabled         = true
      cloudWatchLogGroupName      = aws_cloudwatch_log_group.sessions.name
      cloudWatchEncryptionEnabled = false
      cloudWatchStreamingEnabled  = true
      idleSessionTimeout          = "15"
      maxSessionDuration          = "60"
      runAsEnabled                = false
      kmsKeyId                    = ""
      shellProfile = {
        linux   = "echo 'NOTICE: this session is recorded to S3 and CloudWatch'; cd ~"
        windows = ""
      }
    }
  })
}

# ---------- Patch Manager ----------
resource "aws_ssm_patch_baseline" "rhel9" {
  name                              = "${var.name_prefix}-rhel9-security"
  description                       = "RHEL 9: auto-approve Critical and Important security updates"
  operating_system                  = "REDHAT_ENTERPRISE_LINUX"
  approved_patches_compliance_level = "HIGH"

  approval_rule {
    approve_after_days  = 0
    compliance_level    = "HIGH"
    enable_non_security = false
    patch_filter {
      key    = "CLASSIFICATION"
      values = ["Security"]
    }
    patch_filter {
      key    = "SEVERITY"
      values = ["Critical", "Important"]
    }
  }
}

resource "aws_ssm_patch_group" "rhel9" {
  baseline_id = aws_ssm_patch_baseline.rhel9.id
  patch_group = var.patch_group
}

# Weekly maintenance window: Sunday 03:00 UTC, one server at a time (rolling)
resource "aws_ssm_maintenance_window" "weekly" {
  name                       = "${var.name_prefix}-weekly-patching"
  schedule                   = "cron(0 3 ? * SUN *)"
  duration                   = 3
  cutoff                     = 1
  allow_unassociated_targets = false
}

resource "aws_ssm_maintenance_window_target" "fleet" {
  window_id     = aws_ssm_maintenance_window.weekly.id
  name          = "rhel9-patch-group"
  resource_type = "INSTANCE"
  targets {
    key    = "tag:Patch Group"
    values = [var.patch_group]
  }
}

resource "aws_ssm_maintenance_window_task" "patch" {
  window_id       = aws_ssm_maintenance_window.weekly.id
  name            = "install-approved-patches"
  task_type       = "RUN_COMMAND"
  task_arn        = "AWS-RunPatchBaseline"
  priority        = 1
  max_concurrency = "1" # rolling: one server at a time
  max_errors      = "1" # stop if a server fails

  targets {
    key    = "WindowTargetIds"
    values = [aws_ssm_maintenance_window_target.fleet.id]
  }

  task_invocation_parameters {
    run_command_parameters {
      parameter {
        name   = "Operation"
        values = ["Install"]
      }
      parameter {
        name   = "RebootOption"
        values = ["RebootIfNeeded"]
      }
    }
  }
}

# ---------- State Manager: desired state, re-applied every 30 minutes ----------
resource "aws_ssm_association" "baseline" {
  name                        = "AWS-ApplyAnsiblePlaybooks"
  association_name            = "${var.name_prefix}-ansible-baseline"
  schedule_expression         = "rate(30 minutes)"
  compliance_severity         = "HIGH"
  apply_only_at_cron_interval = false

  targets {
    key    = "tag:Patch Group"
    values = [var.patch_group]
  }

  parameters = {
    SourceType          = "S3"
    SourceInfo          = jsonencode({ path = "https://s3.amazonaws.com/${aws_s3_bucket.fleet.id}/ansible/baseline.yml" })
    InstallDependencies = "False"
    PlaybookFile        = "baseline.yml"
    ExtraVariables      = "SSM=True"
    Check               = "False"
    Verbose             = "-v"
  }

  depends_on = [aws_s3_object.baseline_playbook, aws_instance.web]
}

# ---------- Inventory: what software is installed on every server ----------
resource "aws_ssm_association" "inventory" {
  name                = "AWS-GatherSoftwareInventory"
  association_name    = "${var.name_prefix}-inventory"
  schedule_expression = "rate(1 day)"

  targets {
    key    = "tag:Patch Group"
    values = [var.patch_group]
  }

  depends_on = [aws_instance.web]
}
