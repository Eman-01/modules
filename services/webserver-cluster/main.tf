# Configure the AWS Provider
provider "aws" {
  region = var.aws_region
}


resource "aws_launch_template" "my_launch_config" {
  image_id      = "ami-02dfbd4ff395f2a1b"
  instance_type = local.instance_type
  vpc_security_group_ids = [aws_security_group.instance.id]
  user_data = base64encode(<<-EOF
    #!/bin/bash
    echo "Hello, World" > index.html
    nohup busybox httpd -f -p ${var.server_port} &
    EOF
  )

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_security_group" "alb_sg" {
  name        = "alb_sg"
  vpc_id = data.aws_vpc.default.id
  ingress {
    from_port   = var.server_port
    to_port     = var.server_port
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
    name = "terraform-example-instance"
    ingress {
        from_port = var.server_port
        to_port= var.server_port
        protocol= "tcp"
        cidr_blocks = ["0.0.0.0/0"]
}
}

data "aws_availability_zones" "available" {}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

resource "aws_autoscaling_group" "my_asg" {
  count               = var.enable_autoscaling ? 1 : 0
  vpc_zone_identifier = data.aws_subnets.default.ids
  min_size            = local.min_size
  max_size            = local.max_size

  launch_template {
    id      = aws_launch_template.my_launch_config.id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.cluster.arn]
  health_check_type = "ELB"

  tag {
    key                 = "Name"
    value               = var.cluster_name
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.custom_tags
  content {
    key = tag.key
    value = tag.value
    propagate_at_launch = true
  } 
  }
}

resource "aws_lb" "my_alb" {
  name               = "my-alb"
  load_balancer_type = "application"
  subnets            = data.aws_subnets.default.ids
  security_groups    = [aws_security_group.alb_sg.id]

}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.my_alb.arn
  port              = var.server_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.cluster.arn
    fixed_response {
      content_type = "text/plain"
      message_body = "404: page not found"
      status_code = 404
    }
  }
}



resource "aws_lb_target_group" "cluster" {
  name     = "cluster-tg"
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

resource "aws_lb_listener_rule" "asg" {
  listener_arn = aws_lb_listener.http.arn
  priority = 100
  condition {
    path_pattern {
      values = ["*"]
    }
  }
  action {
    type = "forward"
    target_group_arn = aws_lb_target_group.cluster.arn
  }
}
