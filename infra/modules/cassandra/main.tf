variable "region" { type = string }
variable "env_name" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "instance_type" { type = string }
variable "nodes" { type = number }
variable "replication_factor" { type = number }
variable "default_consistency" { type = string }
variable "repair_cron" { type = string }

locals {
  name = "${var.env_name}-cassandra"
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

data "aws_vpc" "selected" {
  id = var.vpc_id
}

resource "aws_security_group" "cassandra" {
  name        = "${local.name}-sg"
  description = "Cassandra intra-cluster and client"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 7000
    to_port     = 7001
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.selected.cidr_block]
  }
  ingress {
    from_port   = 7199
    to_port     = 7199
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.selected.cidr_block]
  }
  ingress {
    from_port   = 9042
    to_port     = 9042
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.selected.cidr_block]
  }
  ingress {
    from_port   = 9160
    to_port     = 9160
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.selected.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_role" "cassandra" {
  name = "${local.name}-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_instance_profile" "cassandra" {
  name = "${local.name}-profile"
  role = aws_iam_role.cassandra.name
}

resource "aws_launch_template" "cassandra" {
  name_prefix   = "${local.name}-lt-"
  image_id      = data.aws_ami.al2023.id
  instance_type = var.instance_type
  iam_instance_profile { name = aws_iam_instance_profile.cassandra.name }
  vpc_security_group_ids = [aws_security_group.cassandra.id]
  user_data = base64encode(templatefile("${path.module}/user_data.sh.tmpl", {
    cluster_name        = local.name,
    default_consistency = var.default_consistency,
    replication_factor  = var.replication_factor
  }))

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 100
      volume_type = "gp3"\n      encrypted   = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = local.name
      Environment = var.env_name
    }
  }
}

resource "aws_autoscaling_group" "cassandra" {
  name                = "${local.name}-asg"
  desired_capacity    = var.nodes
  max_size            = var.nodes
  min_size            = var.nodes
  vpc_zone_identifier = var.subnet_ids
  health_check_type   = "EC2"
  launch_template {
    id      = aws_launch_template.cassandra.id
    version = "$Latest"
  }
  tag {
    key                 = "Name"
    value               = local.name
    propagate_at_launch = true
  }
}

resource "aws_cloudwatch_event_rule" "repair" {
  name                = "${local.name}-repair"
  schedule_expression = "cron(${var.repair_cron})"
}

output "security_group_id" {
  value = aws_security_group.cassandra.id
}

output "asg_name" {
  value = aws_autoscaling_group.cassandra.name
}
