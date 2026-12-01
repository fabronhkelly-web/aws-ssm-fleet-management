# Destroys the whole fleet: servers, NAT gateway, endpoints, SSM config, bucket. Run from the repo root.
terraform -chdir=terraform destroy -auto-approve
Write-Host "Running fleet servers left (should be none):"
aws ec2 describe-instances --filters "Name=tag:Patch Group,Values=rhel9-lab" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].InstanceId" --output text
Write-Host "NAT gateways still available (should be none):"
aws ec2 describe-nat-gateways --filter "Name=tag:Name,Values=ssm-fleet-nat" "Name=state,Values=available" --query "NatGateways[].NatGatewayId" --output text
