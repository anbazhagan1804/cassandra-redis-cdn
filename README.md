# Scalable Distributed Video CDN (Terraform + Design)

This repo provides a ready-to-apply Terraform baseline for a global video streaming CDN plus the design rationale (see `DESIGN.md`). It targets low latency, high traffic, and regional isolation.

## Structure
- `infra/` – Terraform root
  - `modules/cdn` – CloudFront + Route53 + WAF wrapper
  - `modules/redis` – ElastiCache Redis replication group
  - `modules/cassandra` – EC2 AutoScaling for Cassandra ring
  - `modules/eks` – EKS control-plane + node groups + add-ons
  - `envs/<region>/region.tfvars` – per-region capacity & TTL knobs
- `DESIGN.md` – system design document

## Quick start
1) Configure backend in `infra/backend.hcl` (S3 bucket, DynamoDB table).
2) Set AWS creds for the target region.
3) Plan/apply per region, e.g.:
```
terraform -chdir=infra init -backend-config=backend.hcl
terraform -chdir=infra plan  -var-file=envs/us-east-1/region.tfvars
terraform -chdir=infra apply -var-file=envs/us-east-1/region.tfvars
```

## Notes
- Modules expect an existing VPC and subnets; pass IDs via vars.
- Cassandra uses i3en NVMe instances and `LocalQuorum` defaults; tune per tfvars.
- Redis starts cluster-mode disabled; increase `redis_shards` when hot keys appear.
- CloudFront uses versioned manifests; Origin Shield enabled; WAF rate-limit configurable.
