data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  az_count          = length(data.aws_availability_zones.available.names)
  eks_desired_nodes = var.eks_node_count_per_az * local.az_count
}

module "eks" {
  source                  = "./modules/eks"
  region                  = var.region
  env_name                = var.env_name
  vpc_id                  = var.vpc_id
  private_subnet_ids      = var.private_subnet_ids
  node_instance_type      = var.eks_node_type
  desired_nodes           = local.eks_desired_nodes
  max_surge_percent       = var.eks_max_surge_percent
  public_subnet_ids       = var.public_subnet_ids
  api_domain_name         = var.api_domain_name
}

module "redis" {
  source                     = "./modules/redis"
  region                     = var.region
  env_name                   = var.env_name
  vpc_id                     = var.vpc_id
  subnet_ids                 = var.private_subnet_ids
  node_type                  = var.redis_node_type
  replicas_per_node          = var.redis_replicas
  shard_count                = var.redis_shards
  maxmemory_policy           = var.redis_maxmemory_policy
  ttl_manifest_seconds       = var.redis_ttl_manifest_seconds
  ttl_token_seconds          = var.redis_ttl_token_seconds
}

module "cassandra" {
  source                  = "./modules/cassandra"
  region                  = var.region
  env_name                = var.env_name
  vpc_id                  = var.vpc_id
  subnet_ids              = var.private_subnet_ids
  instance_type           = var.cassandra_instance_type
  nodes                   = var.cassandra_nodes_per_region
  replication_factor      = var.cassandra_rf
  default_consistency     = var.cassandra_consistency
  repair_cron             = var.cassandra_repair_cron
}

module "cdn" {
  providers = { aws = aws.us_east_1 }

  origin_bucket_name        = var.origin_bucket_name
  create_origin_bucket      = var.create_origin_bucket

  source                   = "./modules/cdn"
  region                   = var.region
  env_name                 = var.env_name
  bucket_log_name          = var.log_bucket_name
  origin_shield_region     = coalesce(var.cdn_origin_shield_region, var.region)
  chunk_ttl_seconds        = var.cdn_chunk_ttl_seconds
  manifest_ttl_seconds     = var.cdn_manifest_ttl_seconds
  key_ttl_seconds          = var.cdn_key_ttl_seconds
  waf_rate_limit           = var.waf_rate_limit
  certificate_arn          = var.certificate_arn
  domain_name              = var.domain_name
  api_domain_name          = var.api_domain_name
}
