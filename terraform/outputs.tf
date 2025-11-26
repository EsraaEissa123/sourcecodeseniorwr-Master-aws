output "alb_dns_name" {
  value = aws_lb.main.dns_name
}

output "rds_endpoint" {
  value = aws_db_instance.default.endpoint
}

output "elasticache_endpoint" {
  value = aws_elasticache_cluster.default.cluster_address
}

output "mq_broker_endpoints" {
  value = aws_mq_broker.default.instances[0].endpoints
}

output "s3_bucket_name" {
  value = aws_s3_bucket.artifacts.id
}
