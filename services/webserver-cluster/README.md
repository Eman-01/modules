# Terraform Web Server Cluster Module

## Overview

This Terraform configuration provisions a scalable **web server cluster on AWS** using:

* **Launch Template** for EC2 instances
* **Auto Scaling Group (ASG)** for scaling
* **Application Load Balancer (ALB)** for traffic distribution
* **Security Groups** for access control

It is designed to be reusable across multiple environments (e.g., dev, production) with configurable inputs.

---

## Architecture

* EC2 instances run a simple web server using `busybox`
* Instances are managed by an Auto Scaling Group
* Traffic is routed through an Application Load Balancer
* Health checks ensure only healthy instances receive traffic

---

## Resources Created

* `aws_launch_template` – Defines EC2 instance configuration
* `aws_autoscaling_group` – Manages scaling of instances
* `aws_lb` – Application Load Balancer
* `aws_lb_listener` – Listens for incoming HTTP traffic
* `aws_lb_target_group` – Routes traffic to instances
* `aws_lb_listener_rule` – Defines routing rules
* `aws_security_group` – Controls access to ALB and instances
* Data sources for:

  * Default VPC
  * Subnets
  * Availability Zones

---

## Requirements

* Terraform >= 1.0
* AWS account
* Configured AWS credentials

---

## Input Variables

| Name            | Description         | Type   | Example       |
| --------------- | ------------------- | ------ | ------------- |
| `aws_region`    | AWS region          | string | `"us-east-1"` |
| `instance_type` | EC2 instance type   | string | `"t2.micro"`  |
| `server_port`   | Port for web server | number | `80`          |
| `min_size`      | Minimum ASG size    | number | `2`           |
| `max_size`      | Maximum ASG size    | number | `5`           |

---

## Usage

### 1. Initialize Terraform

```bash
terraform init
```

### 2. Preview Changes

```bash
terraform plan
```

### 3. Apply Configuration

```bash
terraform apply
```

---

## How It Works

1. A launch template defines how EC2 instances are created
2. The Auto Scaling Group launches instances across subnets
3. The ALB distributes incoming traffic to instances
4. Health checks ensure only healthy instances receive traffic
5. Scaling is controlled via `min_size` and `max_size`

---

## Security

* ALB allows inbound traffic on the configured server port
* Instances allow inbound traffic from all IPs (for demo purposes)
* Outbound traffic is unrestricted

**Note:** For production, restrict `cidr_blocks` to trusted sources.

---

## Module Usage Example

```hcl
module "webserver_cluster" {
  source = "github.com/your-username/terraform-aws-webserver-cluster?ref=v0.0.2"

  aws_region    = "us-east-1"
  instance_type = "t2.micro"
  server_port   = 80
  min_size      = 2
  max_size      = 5
}
```

---

## Customization Ideas

* Add HTTPS (SSL/TLS) support
* Use a custom AMI instead of hardcoded one
* Integrate with Route 53 for DNS
* Add logging and monitoring (CloudWatch)
* Restrict security groups

---

## Notes

* The AMI ID is hardcoded and region-specific
* Default VPC is used
* This setup is ideal for learning and testing, not production-ready without improvements

---

## Cleanup

To destroy all resources:

```bash
terraform destroy
```

