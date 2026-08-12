#!/usr/bin/env bash
set -euo pipefail

digest=sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
manifest="$(helm template gandi charts/cert-manager-webhook-gandi \
  --set image.repository=ghcr.io/sentrisense/cert-manager-webhook-gandi \
  --set image.digest="$digest")"

grep -Fq "image: \"ghcr.io/sentrisense/cert-manager-webhook-gandi@$digest\"" <<<"$manifest"
grep -Fq 'value: "acme.bwolf.me"' <<<"$manifest"

if [[ -n "${EXPECTED_IMAGE_DIGEST:-}" ]]; then
  [[ "$EXPECTED_IMAGE_DIGEST" =~ ^sha256:[0-9a-f]{64}$ ]]
fi
