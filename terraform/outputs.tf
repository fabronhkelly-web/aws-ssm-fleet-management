output "instance_ids" {
  value = aws_instance.web[*].id
}

output "ami_used" {
  value = local.ami_id
}

output "bucket" {
  value = aws_s3_bucket.fleet.id
}

output "baseline_association_id" {
  value = aws_ssm_association.baseline.association_id
}

output "maintenance_window_id" {
  value = aws_ssm_maintenance_window.weekly.id
}
