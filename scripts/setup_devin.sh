#!/usr/bin/env bash
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: set environment variables and run this script
# Required env: DEVIN_BASE_URL, DEVIN_ADMIN_TOKEN
# Optional env: GITHUB_TOKEN, LINEAR_API_KEY, REPO, WEBHOOK_URL, LINEAR_WORKSPACE_ID

DEVIN_BASE_URL="${DEVIN_BASE_URL:-https://api.devin.ai/v3}"
if [ -z "${DEVIN_ADMIN_TOKEN:-}" ]; then
  echo "Please export DEVIN_ADMIN_TOKEN before running."
  exit 1
fi

# Optional org scoping: if set, requests use /organizations/{org_id}/... and include a header
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  ORG_PREFIX="organizations/$DEVIN_ORG_ID"
else
  ORG_PREFIX=""
fi

echo "Creating API key 'cli-key'..."
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}admin/keys" \
    -H "Authorization: Bearer $DEVIN_ADMIN_TOKEN" \
    -H "Content-Type: application/json" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
    -d @- <<'JSON'
else
  curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}admin/keys" \
    -H "Authorization: Bearer $DEVIN_ADMIN_TOKEN" \
    -H "Content-Type: application/json" \
    -d @- <<'JSON'
fi
{
  "name": "cli-key",
  "scopes": ["chat","integrations"],
  "expires_in_days": 365
}
JSON

if [ -n "${GITHUB_TOKEN:-}" ]; then
  echo "Configuring GitHub integration..."
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
    curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}integrations/github" \
      -H "Authorization: Bearer $DEVIN_ADMIN_TOKEN" \
      -H "Content-Type: application/json" \
      -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
      -d @- <<JSON
  else
    curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}integrations/github" \
      -H "Authorization: Bearer $DEVIN_ADMIN_TOKEN" \
      -H "Content-Type: application/json" \
      -d @- <<JSON
  fi
{
  "github_token": "${GITHUB_TOKEN}",
  "repos": ["${REPO:-owner/REPO}"],
  "webhook_url": "${WEBHOOK_URL:-https://example.com/webhook/github}"
}
JSON
else
  echo "Skipping GitHub integration (GITHUB_TOKEN not set)."
fi

if [ -n "${LINEAR_API_KEY:-}" ]; then
  echo "Configuring Linear integration..."
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
    curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}integrations/linear" \
      -H "Authorization: Bearer $DEVIN_ADMIN_TOKEN" \
      -H "Content-Type: application/json" \
      -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
      -d @- <<JSON
  else
    curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}integrations/linear" \
      -H "Authorization: Bearer $DEVIN_ADMIN_TOKEN" \
      -H "Content-Type: application/json" \
      -d @- <<JSON
  fi
{
  "linear_api_key": "${LINEAR_API_KEY}",
  "workspace_id": "${LINEAR_WORKSPACE_ID:-your_linear_team_id}",
  "webhook_url": "${WEBHOOK_URL:-https://example.com/webhook/linear}"
}
JSON
else
  echo "Skipping Linear integration (LINEAR_API_KEY not set)."
fi

echo "Done."
