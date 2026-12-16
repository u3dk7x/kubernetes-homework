#!/usr/bin/env bash
# Install or upgrade the whole application with Helm:  ./deploy.sh
#   RELEASE   Helm release name   (default: webapp)
#   NAMESPACE target namespace    (default: u3dk7x – the Neptun code; created by Helm if missing)
#   extra arguments are passed to helm, e.g.  ./deploy.sh --set loadGenerator.config.requestInterval=5
set -euo pipefail

RELEASE="${RELEASE:-webapp}"
NAMESPACE="${NAMESPACE:-u3dk7x}"
ROOT="$(cd "$(dirname "$0")" && pwd)"
CHART="$ROOT/helm/webapp"

# 1. Helm present?
if ! command -v helm >/dev/null 2>&1; then
  echo "ERROR: helm is not installed (https://helm.sh/docs/intro/install/)" >&2
  exit 1
fi
echo "Helm: $(helm version --short)"

# nginx/ is the single source of the page + config; the chart ships a copy in files/
cp "$ROOT/nginx/nginx.conf" "$ROOT/nginx/index.html" "$CHART/files/"

# 2./3. install if the release does not exist, upgrade if it does
if helm status "$RELEASE" -n "$NAMESPACE" >/dev/null 2>&1; then
  echo "Release '$RELEASE' exists in namespace '$NAMESPACE' -> upgrade"
else
  echo "Release '$RELEASE' not found in namespace '$NAMESPACE' -> install"
fi
helm upgrade --install "$RELEASE" "$CHART" \
  --namespace "$NAMESPACE" --create-namespace \
  --wait --timeout 5m "$@"

# 5. show the result
echo
helm status "$RELEASE" -n "$NAMESPACE"
echo
kubectl get deploy,svc,hpa,cm -n "$NAMESPACE" -l app.kubernetes.io/instance="$RELEASE"
