variable "region" {
  type    = string
  default = "us-east-1"
}

variable "name_prefix" {
  type    = string
  default = "ssm-fleet"
}

variable "instance_count" {
  description = "Number of RHEL 9 servers in the fleet"
  type        = number
  default     = 2
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}

variable "use_golden_ami" {
  description = "true = launch from Project 1's STIG golden AMI; false = plain Red Hat RHEL 9 AMI + bootstrap script"
  type        = bool
  default     = true
}

variable "golden_ami_parameter" {
  type    = string
  default = "/golden-ami/rhel9-stig/latest"
}

variable "patch_group" {
  type    = string
  default = "rhel9-lab"
}
