variable "region" {
  type = string
}

variable "env_name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "edge_hit_goal" {
  type = number
}

variable "target_rps" {
  type = number
}

variable "redis_node_type" {
  type = string
}

variable "redis_replicas" {
  type = number
}

variable "redis_shards" {
  type = number
}

variable "redis_ttl_manifest_seconds" {
  type = number
}

variable "redis_ttl_token_seconds" {
  type = number
}

variable "redis_maxmemory_policy" {
  type    = string
  default = "allkeys-lfu"
}

variable "cassandra_instance_type" {
  type = string
}

variable "cassandra_nodes_per_region" {
  type = number
}

variable "cassandra_rf" {
  type = number
}

variable "cassandra_consistency" {
  type = string
}

variable "cassandra_repair_cron" {
  type    = string
  default = "0 3 * * 0"
}

variable "eks_node_type" {
  type = string
}

variable "eks_node_count_per_az" {
  type = number
}

variable "eks_max_surge_percent" {
  type = number
}

variable "cdn_chunk_ttl_seconds" {
  type = number
}

variable "cdn_manifest_ttl_seconds" {
  type = number
}

variable "cdn_key_ttl_seconds" {
  type = number
}

variable "cdn_origin_shield_region" {
  type    = string
  default = null
}

variable "waf_rate_limit" {
  type = number
}

variable "log_bucket_name" {
  type    = string
  default = null
}

variable "certificate_arn" {
  type    = string
  default = null
}

variable "domain_name" {
  type    = string
  default = null
}

variable "origin_bucket_name" {
  type    = string
  default = null
}

variable "create_origin_bucket" {
  type    = bool
  default = true
}

variable "api_domain_name" {
  type    = string
  default = null
}
