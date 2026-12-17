#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

RELEASE=webapp
NAMESPACE=u3dk7x
CHART=./helm/webapp

if ! command -v helm >/dev/null 2>&1; then
  echo "Hiba: a Helm nincs telepítve." >&2
  exit 1
fi

mkdir -p "$CHART/files"
cp nginx/nginx.conf nginx/index.html "$CHART/files/"

helm upgrade --install "$RELEASE" "$CHART" \
  --namespace "$NAMESPACE" \
  --create-namespace \
  --reset-values \
  --wait \
  --timeout 5m \
  "$@" >/dev/null

helm status "$RELEASE" --namespace "$NAMESPACE"
