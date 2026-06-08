# CloudFront na frente do IIS: dá um domínio *.cloudfront.net (que o filtro da FIAP libera,
# ao contrário do IP cru "Unrated") + HTTPS. Sem cache (app dinâmico), com WebSocket (SignalR).
resource "aws_cloudfront_distribution" "app" {
  enabled         = true
  comment         = "${var.projeto} - app (bypass filtro FIAP + HTTPS)"
  http_version    = "http2"
  price_class     = "PriceClass_All" # inclui edge de São Paulo (rede da FIAP)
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

    # políticas gerenciadas: sem cache + repassa tudo (headers/cookies/query) — necessário p/ app dinâmico + SignalR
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
  description = "URL HTTPS via CloudFront (libera pelo filtro da FIAP)"
  value       = "https://${aws_cloudfront_distribution.app.domain_name}/"
}
