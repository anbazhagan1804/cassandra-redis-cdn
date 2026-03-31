terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

variable "region" { type = string }
variable "env_name" { type = string }
variable "bucket_log_name" { type = string, default = null }
variable "origin_shield_region" { type = string }
variable "chunk_ttl_seconds" { type = number }
variable "manifest_ttl_seconds" { type = number }
variable "key_ttl_seconds" { type = number }
variable "waf_rate_limit" { type = number }
variable "certificate_arn" { type = string, default = null }
variable "domain_name" { type = string, default = null }
variable "api_domain_name" { type = string, default = null }
variable "origin_bucket_name" { type = string, default = null }
variable "create_origin_bucket" { type = bool, default = true }

locals {
  origin_bucket_name = coalesce(var.origin_bucket_name, "${var.env_name}-video-origin-${var.region}")
}

resource "aws_s3_bucket" "origin" {
  count         = var.create_origin_bucket ? 1 : 0
  bucket        = local.origin_bucket_name
  force_destroy = false
  tags = { Environment = var.env_name }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle_rule {
    id      = "logs-retention"
    enabled = true
    expiration { days = 365 }
  }
}

resource "aws_s3_bucket_public_access_block" "origin" {
  count  = var.create_origin_bucket ? 1 : 0
  bucket = aws_s3_bucket.origin[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "origin" {
  count  = var.create_origin_bucket ? 1 : 0
  bucket = aws_s3_bucket.origin[0].id
  rule { object_ownership = "BucketOwnerEnforced" }
}

data "aws_s3_bucket" "origin" {
  count = var.create_origin_bucket ? 0 : 1
  bucket = local.origin_bucket_name
}

resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = "${var.env_name}-oac"
  description                       = "OAC for S3 origin"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_wafv2_web_acl" "this" {
  name        = "${var.env_name}-cdn-waf"
  scope       = "CLOUDFRONT"
  description = "Rate limit baseline"

  default_action { allow {} }

  rule {
    name     = "RateLimit"
    priority = 1
    action { block {} }
    statement {
      rate_based_statement {
        limit              = var.waf_rate_limit
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "rate-limit"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "cdn-waf"
    sampled_requests_enabled   = true
  }
}

resource "aws_cloudfront_distribution" "cdn" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "${var.env_name} video CDN"
  aliases         = compact([var.domain_name])

  origin {
    domain_name = var.create_origin_bucket ? aws_s3_bucket.origin[0].bucket_regional_domain_name : data.aws_s3_bucket.origin[0].bucket_regional_domain_name
    origin_id   = "s3-origin"
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
    s3_origin_config { origin_access_identity = null }
    origin_shield {
      enabled              = true
      origin_shield_region = var.origin_shield_region
    }
  }

  default_cache_behavior {
    target_origin_id       = "s3-origin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.chunks.id
    origin_request_policy_id = aws_cloudfront_origin_request_policy.origin_headers.id
  }

  ordered_cache_behavior {
    path_pattern           = "*.m3u8"
    target_origin_id       = "s3-origin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.manifests.id
    origin_request_policy_id = aws_cloudfront_origin_request_policy.origin_headers.id
  }

  ordered_cache_behavior {
    path_pattern           = "keys/*"
    target_origin_id       = "s3-origin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = false
    cache_policy_id        = aws_cloudfront_cache_policy.keys.id
    origin_request_policy_id = aws_cloudfront_origin_request_policy.origin_headers.id
  }

  dynamic "logging_config" {
    for_each = var.bucket_log_name == null ? [] : [var.bucket_log_name]
    content {
      bucket          = "${logging_config.value}.s3.amazonaws.com"
      include_cookies = false
    }
  }

  viewer_certificate {
    acm_certificate_arn            = var.certificate_arn
    ssl_support_method             = var.certificate_arn != null ? "sni-only" : null
    minimum_protocol_version       = "TLSv1.2_2021"
    cloudfront_default_certificate = var.certificate_arn == null
  }

  restrictions {
    geo_restriction { restriction_type = "none" }
  }

  web_acl_id = aws_wafv2_web_acl.this.arn
}

resource "aws_cloudfront_cache_policy" "chunks" {
  name        = "${var.env_name}-chunks"
  default_ttl = var.chunk_ttl_seconds
  max_ttl     = var.chunk_ttl_seconds
  min_ttl     = 0
  parameters_in_cache_key_and_forwarded_to_origin {
    cookies_config { cookie_behavior = "none" }
    headers_config { header_behavior = "none" }
    query_strings_config {
      query_string_behavior = "whitelist"
      query_strings         = ["v"]
    }
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true
  }
}

resource "aws_cloudfront_cache_policy" "manifests" {
  name        = "${var.env_name}-manifests"
  default_ttl = var.manifest_ttl_seconds
  max_ttl     = var.manifest_ttl_seconds
  min_ttl     = 0
  parameters_in_cache_key_and_forwarded_to_origin {
    cookies_config { cookie_behavior = "none" }
    headers_config { header_behavior = "none" }
    query_strings_config {
      query_string_behavior = "whitelist"
      query_strings         = ["v"]
    }
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true
  }
}

resource "aws_cloudfront_cache_policy" "keys" {
  name        = "${var.env_name}-keys"
  default_ttl = var.key_ttl_seconds
  max_ttl     = var.key_ttl_seconds
  min_ttl     = 0
  parameters_in_cache_key_and_forwarded_to_origin {
    cookies_config { cookie_behavior = "none" }
    headers_config { header_behavior = "none" }
    query_strings_config { query_string_behavior = "none" }
    enable_accept_encoding_brotli = false
    enable_accept_encoding_gzip   = false
  }
}

resource "aws_cloudfront_origin_request_policy" "origin_headers" {
  name = "${var.env_name}-origin-headers"
  headers_config {
    header_behavior = "whitelist"
    headers = ["Origin", "Referer", "User-Agent"]
  }
  cookies_config { cookie_behavior = "none" }
  query_strings_config { query_string_behavior = "all" }
}

output "distribution_id" { value = aws_cloudfront_distribution.cdn.id }
output "domain_name"     { value = aws_cloudfront_distribution.cdn.domain_name }
output "origin_bucket"   { value = local.origin_bucket_name }
