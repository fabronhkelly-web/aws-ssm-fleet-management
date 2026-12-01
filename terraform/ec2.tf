# AMI: Project 1's golden image (preferred) or plain Red Hat RHEL 9 as a fallback
data "aws_ssm_parameter" "golden" {
  count = var.use_golden_ami ? 1 : 0
  name  = var.golden_ami_parameter
}

data "aws_ami" "rhel9" {
  most_recent = true
  owners      = ["309956199498"]
  filter {
    name   = "name"
    values = ["RHEL-9.*_HVM-*-x86_64-*-Hourly2-GP3"]
  }
}

locals {
  # AWS provider v5 marks every SSM parameter value as sensitive; an AMI ID is not a secret,
  # so unwrap it here or the ami_used output fails with "Output refers to sensitive values".
  ami_id = var.use_golden_ami ? nonsensitive(data.aws_ssm_parameter.golden[0].value) : data.aws_ami.rhel9.id
  # Fallback only: plain RHEL has no SSM agent or Ansible, so install them at first boot
  bootstrap = <<-EOT
    #!/bin/bash
    dnf -y install https://s3.amazonaws.com/ec2-downloads-windows/SSMAgent/latest/linux_amd64/amazon-ssm-agent.rpm ansible-core
    systemctl enable --now amazon-ssm-agent
  EOT
}

resource "aws_instance" "web" {
  count                  = var.instance_count
  ami                    = local.ami_id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.servers.id]
  iam_instance_profile   = aws_iam_instance_profile.server.name
  # No key_name on purpose: there is no SSH key for these servers at all.
  user_data = var.use_golden_ami ? null : local.bootstrap

  metadata_options {
    http_tokens   = "required" # IMDSv2 only
    http_endpoint = "enabled"
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name          = "${var.name_prefix}-web-${count.index + 1}"
    Role          = "web"
    Environment   = "lab"
    "Patch Group" = var.patch_group
  }

  depends_on = [aws_vpc_endpoint.ssm, aws_nat_gateway.nat]
}
