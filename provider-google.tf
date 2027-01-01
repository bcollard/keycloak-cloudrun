provider "google" {
  project = var.gcp_project
  region  = var.gcp_region
  zone    = var.gcp_zone

  default_labels = {
    "managed-by"       = "terraform"
    "owner"            = "baptiste-collard"
    "end-date"         = "2026-12-31"
    "weekend-shutdown" = "yes"
  }
}


# Only for the certificate's DNS authorization record: the zone can live in
# another project that the main credentials cannot write to.
provider "google" {
  alias       = "dns"
  project     = var.dns_project
  credentials = var.dns_credentials_file == null ? null : file(pathexpand(var.dns_credentials_file))
}
