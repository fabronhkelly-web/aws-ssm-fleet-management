data "aws_caller_identity" "current" {}

# One bucket for: the Ansible playbook State Manager applies, and Session Manager transcripts.
resource "aws_s3_bucket" "fleet" {
  bucket        = "${var.name_prefix}-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "fleet" {
  bucket                  = aws_s3_bucket.fleet.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "fleet" {
  bucket = aws_s3_bucket.fleet.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_object" "baseline_playbook" {
  bucket = aws_s3_bucket.fleet.id
  key    = "ansible/baseline.yml"
  source = "${path.module}/../ansible/baseline.yml"
  etag   = filemd5("${path.module}/../ansible/baseline.yml")
}

resource "aws_cloudwatch_log_group" "sessions" {
  name              = "/ssm/session-logs"
  retention_in_days = 30
}
