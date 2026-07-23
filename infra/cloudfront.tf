# CloudFront fronts IIS with an HTTPS *.cloudfront.net domain accepted by FIAP's filter.
# Caching is disabled for the dynamic application, and WebSocket traffic supports SignalR.
resource "aws_cloudfront_distribution" "app" {
  enabled         = true
  comment         = "${var.projeto} - HTTPS application endpoint"
  http_version    = "http2"
  price_class     = "PriceClass_All" # Includes the Sao Paulo edge location used by FIAP's network.
  is_ipv6_enabled = true

  origin {
    domain_name = aws_eip.web.public_dns
    origin_id   = "ec2-web"
    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "ec2-web"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods         = ["GET", "HEAD"]
    compress               = false

    # Managed policies disable caching and forward headers, cookies, and query strings.
    cache_policy_id          = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad" # Managed-CachingDisabled
    origin_request_policy_id = "216adef6-5c7f-47e4-b989-5492eafa07d3" # Managed-AllViewer
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = { Name = "${var.projeto}-cdn" }
}

output "cloudfront_url" {
  description = "HTTPS application URL served through CloudFront"
  value       = "https://${aws_cloudfront_distribution.app.domain_name}/"
}
