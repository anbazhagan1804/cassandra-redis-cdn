output "cdn_domain" {
  value = module.cdn.domain_name
}

output "redis_primary_endpoint" {
  value = module.redis.primary_endpoint
}

output "cassandra_asg" {
  value = module.cassandra.asg_name
}

output "eks_cluster_name" {
  value = module.eks.cluster_name
}
