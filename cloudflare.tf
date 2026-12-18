# DNS for jyablonski.dev, migrated here from a Route53 hosted zone (2026-08) to drop the
# $0.50/mo zone fee. The domain is registered at Squarespace; its nameservers must point at
# the cloudflare_zone_name_servers output for this zone to be live.

resource "cloudflare_zone" "jacobs_website" {
  account = {
    id = var.cloudflare_account_id
  }
  name = local.website_domain
  type = "full"
}

# CloudFront-backed records stay DNS-only (proxied = false) so Cloudflare's CDN doesn't
# stack in front of CloudFront. Cloudflare flattens the apex CNAME automatically.
# ttl = 1 is Cloudflare's "automatic" TTL sentinel.
resource "cloudflare_dns_record" "website_apex" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = local.website_domain
  type    = "CNAME"
  content = aws_cloudfront_distribution.website_v2.domain_name
  ttl     = 1
  proxied = false
}

resource "cloudflare_dns_record" "website_www" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "www.${local.website_domain}"
  type    = "CNAME"
  content = aws_cloudfront_distribution.website_v2.domain_name
  ttl     = 1
  proxied = false
}

resource "cloudflare_dns_record" "doqs" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "doqs.${local.website_domain}"
  type    = "CNAME"
  content = aws_cloudfront_distribution.doqs_distribution.domain_name
  ttl     = 1
  proxied = false
}

# Legacy hostname follows the OCI baseline host, where Caddy redirects it to the canonical URL.
resource "cloudflare_dns_record" "dashboard" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "nbadashboard.${local.website_domain}"
  type    = "CNAME"
  content = "baseline.${local.website_domain}"
  ttl     = local.dashboard_dns_ttl
  proxied = false
}

# DNS-only: the OCI instance's reserved address is stable across instance replacement and Caddy terminates TLS directly.
resource "cloudflare_dns_record" "baseline" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "baseline.${local.website_domain}"
  type    = "A"
  content = oci_core_public_ip.a1_flex.ip_address
  ttl     = local.dashboard_dns_ttl
  proxied = false
}

# DNS-only: Cloudflare's proxy buffers responses, which breaks SSE streaming used by MCP.
resource "cloudflare_dns_record" "mcp" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "mcp.${local.website_domain}"
  type    = "A"
  content = oci_core_public_ip.a1_flex.ip_address
  ttl     = local.dashboard_dns_ttl
  proxied = false
}

resource "cloudflare_dns_record" "stats" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "stats.${local.website_domain}"
  type    = "A"
  content = oci_core_public_ip.a1_flex.ip_address
  ttl     = local.dashboard_dns_ttl
  proxied = false
}

resource "cloudflare_dns_record" "wow" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = "wow.${local.website_domain}"
  type    = "A"
  content = oci_core_public_ip.a1_flex.ip_address
  ttl     = local.dashboard_dns_ttl
  proxied = false
}

# Proves ownership of the domain to Google, which GCP's OAuth brand verification requires.
# The escaped inner quotes match how Cloudflare stores TXT content; without them the
# provider reports a diff on every plan.
resource "cloudflare_dns_record" "google_site_verification" {
  zone_id = cloudflare_zone.jacobs_website.id
  name    = local.website_domain
  type    = "TXT"
  content = "\"google-site-verification=UKbm1xcdfzkXraxuSQzsaV-R0D-p4-BOQ4QlRbIW1qk\""
  ttl     = 1
}

# ACM auto-renewal depends on this validation CNAME staying resolvable.
# The filter skips the wildcard SAN's entry: AWS returns the same validation record
# for jyablonski.dev and *.jyablonski.dev (hashicorp/terraform-provider-aws#16913).
resource "cloudflare_dns_record" "website_cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.jacobs_website_cert.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
    if contains(concat([aws_acm_certificate.jacobs_website_cert.domain_name], tolist(aws_acm_certificate.jacobs_website_cert.subject_alternative_names)), "*.${dvo.domain_name}") == false
  }

  zone_id = cloudflare_zone.jacobs_website.id
  name    = trimsuffix(each.value.name, ".")
  type    = each.value.type
  content = trimsuffix(each.value.record, ".")
  ttl     = 60
  proxied = false
}

output "cloudflare_zone_name_servers" {
  description = "The domain's nameservers — must match what's configured at the Squarespace registrar."
  value       = cloudflare_zone.jacobs_website.name_servers
}
