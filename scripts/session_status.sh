#!/usr/bin/env bash
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: export DEVIN_BASE_URL and DEVIN_API_KEY and set SESSION_ID

if [ -z "${SESSION_ID:-}" ]; then
  echo "Please set SESSION_ID to query status."
  exit 1
fi

DEVIN_BASE_URL="${DEVIN_BASE_URL:-https://api.devin.ai/v3}"
if [ -z "${DEVIN_API_KEY:-}" ]; then
  echo "Please export DEVIN_API_KEY before running."
  exit 1
fi

# Optional org scoping: use 'organizations/<id>/' when set, otherwise no prefix.
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  ORG_PREFIX="organizations/$DEVIN_ORG_ID"
else
  ORG_PREFIX=""
fi

echo "Fetching session status..."
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  curl -sS -X GET "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}sessions/$SESSION_ID/status" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" | jq '.'
else
  curl -sS -X GET "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}sessions/$SESSION_ID/status" \
    -H "Authorization: Bearer $DEVIN_API_KEY" | jq '.'
fi

echo "Requesting a short human-friendly status summary..."
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}sessions/$SESSION_ID/actions" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
    -d '{"action":"status_summary","params":{"length":"short"}}' | jq '.'
else
  curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}sessions/$SESSION_ID/actions" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -d '{"action":"status_summary","params":{"length":"short"}}' | jq '.'
fi
