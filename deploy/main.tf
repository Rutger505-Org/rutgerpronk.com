# Namespace
resource "kubernetes_namespace" "app" {
  metadata {
    name = "${var.application_name}-${terraform.workspace}"
  }
}

# ConfigMap
resource "kubernetes_config_map" "app" {
  depends_on = [kubernetes_namespace.app]

  metadata {
    name      = "${var.application_name}-config"
    namespace = kubernetes_namespace.app.metadata[0].name
  }

  data = var.config
}

# Secret
resource "kubernetes_secret" "app" {
  depends_on = [kubernetes_namespace.app]

  metadata {
    name      = "${var.application_name}-secret"
    namespace = kubernetes_namespace.app.metadata[0].name
  }

  data = var.secrets
}

# Deployment
resource "kubernetes_deployment" "app" {
  depends_on = [
    kubernetes_namespace.app,
    kubernetes_config_map.app,
    kubernetes_secret.app,
  ]

  metadata {
    name      = "${var.application_name}-deployment"
    namespace = kubernetes_namespace.app.metadata[0].name
  }

  timeouts {
    create = "5m"
    update = "5m"
    delete = "1m"
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = {
        app = "${var.application_name}-deployment"
      }
    }

    template {
      metadata {
        labels = {
          app = "${var.application_name}-deployment"
        }
      }

      spec {
        automount_service_account_token = false

        container {
          name  = var.application_name
          image = var.image

          resources {
            limits = {
              cpu    = "1000m"
              memory = "512Mi"
            }
            requests = {
              cpu    = "250m"
              memory = "256Mi"
            }
          }

          port {
            container_port = var.application_port
          }

          # The rollout (and so the deploy) only succeeds once the app answers;
          # until then the previous pod keeps serving.
          readiness_probe {
            http_get {
              path = "/api/health"
              port = var.application_port
            }
            period_seconds    = 5
            timeout_seconds   = 3
            failure_threshold = 3
          }

          env_from {
            config_map_ref {
              name = kubernetes_config_map.app.metadata[0].name
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret.app.metadata[0].name
            }
          }
        }
      }
    }
  }
}

# Service
resource "kubernetes_service" "app" {
  depends_on = [kubernetes_namespace.app]

  metadata {
    name      = "${var.application_name}-service"
    namespace = kubernetes_namespace.app.metadata[0].name
  }

  spec {
    selector = {
      app = kubernetes_deployment.app.metadata[0].name
    }

    port {
      port        = 80
      target_port = var.application_port
      protocol    = "TCP"
    }

    type = "ClusterIP"
  }
}

# Redirect http to https (Traefik serves both entrypoints otherwise)
resource "kubernetes_manifest" "https_redirect" {
  depends_on = [kubernetes_namespace.app]

  manifest = {
    apiVersion = "traefik.io/v1alpha1"
    kind       = "Middleware"
    metadata = {
      name      = "https-redirect"
      namespace = kubernetes_namespace.app.metadata[0].name
    }
    spec = {
      redirectScheme = {
        scheme    = "https"
        permanent = true
      }
    }
  }
}

# Only production may be indexed (workspaces: production / pr-<N>)
locals {
  is_production = terraform.workspace == "production"
  namespace     = kubernetes_namespace.app.metadata[0].name
  middlewares = concat(
    ["${local.namespace}-https-redirect@kubernetescrd"],
    local.is_production ? [] : ["${local.namespace}-noindex@kubernetescrd"],
  )
}

# Keep previews out of search results. A header instead of a robots.txt
# Disallow: Google must be able to crawl a page to see its noindex.
resource "kubernetes_manifest" "noindex" {
  count      = local.is_production ? 0 : 1
  depends_on = [kubernetes_namespace.app]

  manifest = {
    apiVersion = "traefik.io/v1alpha1"
    kind       = "Middleware"
    metadata = {
      name      = "noindex"
      namespace = local.namespace
    }
    spec = {
      headers = {
        customResponseHeaders = {
          "X-Robots-Tag" = "noindex, nofollow"
        }
      }
    }
  }
}

# Ingress
resource "kubernetes_ingress_v1" "app" {
  depends_on = [
    kubernetes_namespace.app,
    kubernetes_service.app,
    kubernetes_manifest.https_redirect,
    kubernetes_manifest.noindex,
  ]

  metadata {
    name      = "${var.application_name}-ingress"
    namespace = kubernetes_namespace.app.metadata[0].name
    annotations = {
      "traefik.ingress.kubernetes.io/router.middlewares" = join(",", local.middlewares)
    }
  }

  spec {
    ingress_class_name = "traefik"

    tls {
      hosts       = [var.hostname]
      secret_name = "${var.application_name}-tls"
    }

    rule {
      host = var.hostname

      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.app.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}

# Certificate
resource "kubernetes_manifest" "app" {
  depends_on = [
    kubernetes_namespace.app,
    kubernetes_ingress_v1.app,
  ]

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Certificate"
    metadata = {
      name      = "${var.application_name}-certificate"
      namespace = kubernetes_namespace.app.metadata[0].name
    }
    spec = {
      secretName  = "${var.application_name}-tls"
      duration    = "2160h" # 90d
      renewBefore = "360h"  # 15d
      dnsNames    = [var.hostname]
      issuerRef = {
        name = var.certificate_issuer
        kind = "ClusterIssuer"
      }
    }
  }
}
