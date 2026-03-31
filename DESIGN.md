# Global Video Streaming CDN – System Design

## Goals
- p95 startup < 200 ms in served regions; 99.95% availability.
- Sustain multi-million RPS control-plane; multi-Tbps media egress.
- Fault containment by region; graceful failover.

## High-level Architecture
- **Delivery:** CloudFront with tiered caching + Origin Shield; signed URLs; WAF/Shield.
- **Origins:** S3 for objects; NLB+ASG for chunk serving; EKS for control-plane APIs.
- **Caches:** Redis for manifests/tokens (cluster-mode off baseline, shard as needed); CloudFront edge/regional caches.
- **Metadata:** Cassandra multi-region (RF=3, LocalQuorum) for session/entitlement; LWT only for rare critical updates.
- **Async fabric:** Kinesis/MSK for signals; SQS/SNS for invalidation fanout and prefetch triggers.
- **Observability:** CloudWatch/Prometheus/Grafana; OpenTelemetry tracing.

## Data partitioning
- S3 key pattern: `${env}/${tenant}/${videoId}/r${replica}/chunk-${seg}-${br}.mp4`.
- Cassandra primary keys: `(region_bucket, user_id)`; `region_bucket = hash(user_id) mod 256` to avoid hotspotting.
- Time-series tables cluster by day for TTL-based expiry.

## Consistency strategy
- Default `LocalQuorum` for reads/writes; cross-region `Quorum` only for control-plane convergence.
- Versioned manifests instead of global invalidations; TTLs: manifest 60 s, token 600 s, chunks 24–72 h.

## Cache hierarchy
1. CloudFront edge cache (short manifest TTL, long chunk TTL, Origin Shield on).
2. Regional edge cache / Origin Shield to dampen origin hits.
3. Mid-tier Redis for manifests/tokens/entitlements with LFU eviction.

## Load balancing & traffic steering
- Route53 latency-based DNS with health checks.
- ALB for HTTPS APIs; NLB for media/ingest.
- EKS HPA on p95 latency + RPS; ASG mixed instances with spot for stateless nodes.

## Fault tolerance
- Multi-AZ everything; Cassandra repair + hinted handoff.
- Redis Multi-AZ with replicas and automatic failover.
- Region evacuation playbook (shift traffic 0→10→100% via Route53).

## Performance targets (order-of-magnitude)
- Edge hit ratio 85–90% for popular titles with tiered caching.
- Manifest p95 50–80 ms cached; chunk p95 70–150 ms in-region.

## IaC approach
- Terraform modules per layer (`cdn`, `redis`, `cassandra`, `eks`).
- S3 backend + DynamoDB lock; workspaces per region; plans gated in CI.

## Scalability levers
- Redis: increase shards/prefix partitioning; switch hot keys to dedicated pools.
- Cassandra: scale nodes per region (6→9), or size up i3en.2xlarge→i3en.3xlarge.
- CloudFront: enable tiered caching and Origin Shield; prefetch top-K titles before releases.

## Security
- CloudFront signed URLs; OAC to S3.
- mTLS service-to-service; IRSA for EKS service accounts; WAF bot/rate rules; SSE everywhere.

## Runbooks (brief)
- Hot-key: identify via Redis keyspace hits; split prefixes; add shards.
- Regional failover: disable unhealthy region in Route53, promote nearest region; ensure S3 CRR present.
- Schema changes: use Cassandra `ALTER` cautiously; run rolling deploy with `LocalQuorum`.
