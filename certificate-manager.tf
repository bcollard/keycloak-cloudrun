# Google-managed wildcard certificate for the load balancer. Google issues and
# renews it; the DNS authorization CNAME must stay in the zone for that.
#
# Rollout: apply with use_certificate_map = false, wait for the certificate to be
# ACTIVE (`make cert-status`), then set use_certificate_map = true and apply again.
locals {
  cm_enabled = var.certificate_manager_domain != null
  cm_name    = local.cm_enabled ? replace(var.certificate_manager_domain, ".", "-") : null
}

resource "google_certificate_manager_dns_authorization" "main" {
  count  = local.cm_enabled ? 1 : 0
  name   = "${local.cm_name}-dns-auth"
  domain = var.certificate_manager_domain
  # Uses _acme-challenge_<id>.<domain>, so _acme-challenge.<domain> stays free
  # for lego (`make server-cert`).
  type = "PER_PROJECT_RECORD"

  depends_on = [google_project_service.apis]
}

resource "google_dns_record_set" "cm_dns_authorization" {
  count        = local.cm_enabled && var.dns_managed_zone != null ? 1 : 0
  provider     = google.dns
  project      = var.dns_project
  managed_zone = var.dns_managed_zone
  name         = google_certificate_manager_dns_authorization.main[0].dns_resource_record[0].name
  type         = google_certificate_manager_dns_authorization.main[0].dns_resource_record[0].type
  ttl          = 300
  rrdatas      = [google_certificate_manager_dns_authorization.main[0].dns_resource_record[0].data]
}

resource "google_certificate_manager_certificate" "main" {
  count = local.cm_enabled ? 1 : 0
  name  = "wildcard-${local.cm_name}"

  managed {
    domains            = ["*.${var.certificate_manager_domain}"]
    dns_authorizations = [google_certificate_manager_dns_authorization.main[0].id]
  }

  depends_on = [google_dns_record_set.cm_dns_authorization]
}

resource "google_certificate_manager_certificate_map" "main" {
  count = local.cm_enabled ? 1 : 0
  name  = "${var.url_map_name}-cert-map"

  depends_on = [google_project_service.apis]
}

# PRIMARY is served for every SNI, and to clients that send none, as the
# directly attached certificate was.
resource "google_certificate_manager_certificate_map_entry" "primary" {
  count        = local.cm_enabled ? 1 : 0
  name         = "primary"
  map          = google_certificate_manager_certificate_map.main[0].name
  matcher      = "PRIMARY"
  certificates = [google_certificate_manager_certificate.main[0].id]
}

output "certificate_dns_record" {
  description = "CNAME to create by hand when dns_managed_zone is not set"
  value       = one(google_certificate_manager_dns_authorization.main[*].dns_resource_record)
}
