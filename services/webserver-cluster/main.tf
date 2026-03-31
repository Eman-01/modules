terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# # Deploys in us-east-1 (default provider)
# resource "aws_s3_bucket" "primary" {
#   bucket = "my-application-primary-bucket"
# }

# # Deploys in us-west-2 (aliased provider)
# resource "aws_s3_bucket" "replica" {
#   provider = aws.us_west
#   bucket   = "my-application-replica-bucket"
# }

# resource "aws_iam_role" "replication" {
#   name = "s3-replication-role"

#   assume_role_policy = jsonencode({
#     Version = "2012-10-17",
#     Statement = [
#       {
#         Effect = "Allow",
#         Principal = {
#           Service = "s3.amazonaws.com"
#         },
#         Action = "sts:AssumeRole"
#       }
#     ]
#   })
# }

# resource "aws_s3_bucket_replication_configuration" "replication" {
#   role   = aws_iam_role.replication.arn
#   bucket = aws_s3_bucket.primary.id

#   rule {
#     id     = "replicate-all"
#     status = "Enabled"

#     destination {
#       bucket        = aws_s3_bucket.replica.arn
#       storage_class = "STANDARD"
#     }
#   }
# }




# -----------------------------
# DATA SOURCES
# -----------------------------
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# -----------------------------
# SECURITY GROUPS
# -----------------------------
resource "aws_security_group" "alb_sg" {
  name   = "${var.cluster_name}-alb-sg"
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "instance" {
  name   = "${var.cluster_name}-instance-sg"
  vpc_id = data.aws_vpc.default.id

  # Allow traffic ONLY from ALB
  ingress {
    from_port       = var.server_port
    to_port         = var.server_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# -----------------------------
# LAUNCH TEMPLATE
# -----------------------------
resource "aws_launch_template" "web" {
  name_prefix   = "${var.cluster_name}-lt-"
  image_id      = var.ami
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.instance.id]

  user_data = base64encode(<<-EOF
  #!/bin/bash
  set -e

  yum update -y
  yum install -y python3

  echo "Hello world v2" > index.html

  nohup python3 -m http.server ${var.server_port} &
  EOF
)
  

  lifecycle {
    create_before_destroy = true
  }
}

# -----------------------------
# TARGET GROUP
# -----------------------------
resource "aws_lb_target_group" "tg" {
  name     = "${var.cluster_name}-tg"
  port     = var.server_port
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

# -----------------------------
# LOAD BALANCER
# -----------------------------
resource "aws_lb" "alb" {
  name               = "${var.cluster_name}-alb"
  load_balancer_type = "application"
  subnets            = data.aws_subnets.default.ids
  security_groups    = [aws_security_group.alb_sg.id]
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg.arn
  }
}

# -----------------------------
# AUTO SCALING GROUP
# -----------------------------
resource "aws_autoscaling_group" "asg" {
  count = var.enable_autoscaling ? 1 : 0

  name_prefix          = "${var.cluster_name}-asg-"
  vpc_zone_identifier  = data.aws_subnets.default.ids
  min_size             = var.min_size
  max_size             = var.max_size
  desired_capacity     = var.min_size
  health_check_type    = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.tg.arn]

  lifecycle {
    create_before_destroy = true
  }

  tag {
    key                 = "Name"
    value               = var.cluster_name
    propagate_at_launch = true
  }
}