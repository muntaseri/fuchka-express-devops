output "instance_id" {
  description = "Eid Rush EC2 instance ID."
  value       = aws_instance.eid_rush.id
}

output "public_ip" {
  description = "Public address assigned to the instance."
  value       = aws_instance.eid_rush.public_ip
}

output "security_group_id" {
  description = "Security group attached to the instance."
  value       = aws_security_group.eid_rush.id
}
