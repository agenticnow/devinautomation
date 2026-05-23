#!/usr/bin/env bash
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: export DEVIN_BASE_URL and DEVIN_API_KEY and optionally REPO and PR_NUMBER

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

REPO="${REPO:-owner/REPO}"
PR_NUMBER="${PR_NUMBER:-1}"

echo "Requesting PR review from Devin for $REPO PR#$PR_NUMBER..."
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  REVIEW_ID=$(curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}reviews" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
    -d @- <<JSON | jq -r '.id'
else
  REVIEW_ID=$(curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}reviews" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -d @- <<JSON | jq -r '.id'
fi
{
  "repo": "$REPO",
  "pr_number": $PR_NUMBER,
  "instructions": "Perform a security and readability review; provide summary, checklist, and suggested changes."
}
JSON
)

echo "Review requested: $REVIEW_ID"
echo "Polling for result..."
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  curl -sS -X GET "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}reviews/$REVIEW_ID" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" | jq '.'
else
  curl -sS -X GET "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}reviews/$REVIEW_ID" \
    -H "Authorization: Bearer $DEVIN_API_KEY" | jq '.'
fi

echo "To publish review comments via Devin (if integrated):"
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  echo "  curl -X POST \"$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}reviews/$REVIEW_ID/publish\" -H \"Authorization: Bearer $DEVIN_API_KEY\" -H \"Content-Type: application/json\" -H \"X-DEVIN-ORG: $DEVIN_ORG_ID\" -d '{\"publish_as\":\"devin-bot\",\"post_to_github\":true}'"
else
  echo "  curl -X POST \"$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}reviews/$REVIEW_ID/publish\" -H \"Authorization: Bearer $DEVIN_API_KEY\" -H \"Content-Type: application/json\" -d '{\"publish_as\":\"devin-bot\",\"post_to_github\":true}'"
fi
