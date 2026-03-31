region                     = "ap-southeast-1"
env_name                   = "prod"
edge_hit_goal              = 0.86
target_rps                 = 200000

vpc_id                     = "vpc-zzzzzzzz"
private_subnet_ids         = ["subnet-aaaa", "subnet-bbbb", "subnet-cccc"]
public_subnet_ids          = ["subnet-dddd", "subnet-eeee", "subnet-ffff"]

redis_node_type            = "cache.m6g.large"
redis_replicas             = 2
redis_shards               = 1
redis_ttl_manifest_seconds = 60
redis_ttl_token_seconds    = 600

cassandra_instance_type    = "i3en.2xlarge"
cassandra_nodes_per_region = 6
cassandra_rf               = 3
cassandra_consistency      = "LocalQuorum"

eks_node_type              = "m6g.4xlarge"
eks_node_count_per_az      = 3

cdn_chunk_ttl_seconds      = 86400
cdn_manifest_ttl_seconds   = 60
cdn_key_ttl_seconds        = 300
cdn_origin_shield_region   = "ap-southeast-1"
waf_rate_limit             = 1700

log_bucket_name            = null
certificate_arn            = null
domain_name                = null
api_domain_name            = null
create_origin_bucket       = true
origin_bucket_name         = null
