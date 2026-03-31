output "alb_dns_name" {
  value       = aws_lb.alb.dns_name
  description = "ALB DNS name"
}

output "asg_name" {
  value       = try(aws_autoscaling_group.asg[0].name, null)
  description = "ASG name"
}

