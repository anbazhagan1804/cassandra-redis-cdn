variable "region" { type = string }
variable "env_name" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "node_type" { type = string }
variable "replicas_per_node" { type = number }
variable "shard_count" { type = number }
variable "maxmemory_policy" { type = string }
variable "ttl_manifest_seconds" { type = number }
variable "ttl_token_seconds" { type = number }

locals {
  name = "${var.env_name}-redis"
}

data "aws_vpc" "selected" {
  id = var.vpc_id
}

resource "aws_security_group" "redis" {
  name        = "${local.name}-sg"
  description = "Redis access"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 6379
    to_port     = 6379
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

resource "aws_elasticache_subnet_group" "redis" {
  name       = "${local.name}-subnets"
  subnet_ids = var.subnet_ids
}

resource "aws_elasticache_parameter_group" "redis" {
  name   = "${local.name}-params"
  family = "redis7"

  parameter {
    name  = "maxmemory-policy"
    value = var.maxmemory_policy
  }
}

resource "aws_elasticache_replication_group" "redis" {
  replication_group_id          = local.name
  description                   = "Redis for manifests/tokens"
  engine                        = "redis"
  engine_version                = "7.0"
  parameter_group_name          = aws_elasticache_parameter_group.redis.name
  subnet_group_name             = aws_elasticache_subnet_group.redis.name
  automatic_failover_enabled    = var.replicas_per_node > 0
  multi_az_enabled              = var.replicas_per_node > 0
  security_group_ids            = [aws_security_group.redis.id]
  node_type                     = var.node_type
  port                          = 6379
  number_cache_clusters         = var.replicas_per_node + 1
  apply_immediately             = true
  at_rest_encryption_enabled    = true
  transit_encryption_enabled    = true
  auto_minor_version_upgrade    = true
  snapshot_retention_limit      = 7
  maintenance_window            = "sun:03:00-sun:04:00"
  preferred_cache_cluster_azs   = null
  tags = {
    Environment = var.env_name
    Service     = "redis"
  }

  lifecycle {
    ignore_changes = [preferred_cache_cluster_azs]
  }
}

output "primary_endpoint" {
  value = aws_elasticache_replication_group.redis.primary_endpoint_address
}

output "reader_endpoint" {
  value = aws_elasticache_replication_group.redis.reader_endpoint_address
}
output "ttl_manifest_seconds" { value = var.ttl_manifest_seconds }
output "ttl_token_seconds"    { value = var.ttl_token_seconds }
