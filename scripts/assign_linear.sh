#!/usr/bin/env bash
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: export DEVIN_BASE_URL, DEVIN_API_KEY, or LINEAR_API_KEY and set ISSUE_ID

if [ -z "${ISSUE_ID:-}" ]; then
  echo "Please set ISSUE_ID to the Linear issue ID."
  exit 1
fi

DEVIN_BASE_URL="${DEVIN_BASE_URL:-https://api.devin.ai/v3}"

# Optional org scoping: use 'organizations/<id>/' when set, otherwise no prefix.
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  ORG_PREFIX="organizations/$DEVIN_ORG_ID"
else
  ORG_PREFIX=""
fi

if [ -n "${DEVIN_API_KEY:-}" ]; then
  echo "Requesting Devin to assign itself to the issue via Devin API..."
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
    curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}tasks/assign" \
      -H "Authorization: Bearer $DEVIN_API_KEY" \
      -H "Content-Type: application/json" \
      -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
      -d @- <<JSON
  else
    curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}tasks/assign" \
      -H "Authorization: Bearer $DEVIN_API_KEY" \
      -H "Content-Type: application/json" \
      -d @- <<JSON
  fi
  {
    "system": "linear",
    "issue_id": "${ISSUE_ID}",
    "assignee": "devin-bot",
    "note": "Please start triage."
  }
  JSON
else
  echo "DEVIN_API_KEY not set; skipping Devin assign call."
fi

if [ -n "${LINEAR_API_KEY:-}" ]; then
  echo "Assigning via Linear GraphQL directly (set DEVIN_LINEAR_USER_ID)..."
  if [ -z "${DEVIN_LINEAR_USER_ID:-}" ]; then
    echo "Please set DEVIN_LINEAR_USER_ID to the Linear user id representing Devin."
    exit 1
  fi
  curl -sS -X POST "https://api.linear.app/graphql" \
    -H "Authorization: Bearer $LINEAR_API_KEY" \
    -H "Content-Type: application/json" \
    -d @- <<JSON | jq '.'
{
  "query": "mutation IssueUpdate($id:ID!, $assigneeId:ID!){ issueUpdate(id:$id, input:{assigneeId:$assigneeId}){ success } }",
  "variables": {"id": "${ISSUE_ID}", "assigneeId": "${DEVIN_LINEAR_USER_ID}"}
}
JSON
else
  echo "LINEAR_API_KEY not set; skipping direct Linear assignment."
fi
