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
  # Build request body in a temp file to avoid heredoc mismatches
  tmpfile=$(mktemp)
  cat >"$tmpfile" <<JSON
{
  "system": "linear",
  "issue_id": "${ISSUE_ID}",
  "assignee": "devin-bot",
  "note": "Please start triage."
}
JSON

  # Prepare headers (include org header when set)
  curl_cmd=(curl -sS -X POST "$DEVIN_BASE_URL/${ORG_PREFIX:+$ORG_PREFIX/}tasks/assign" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json")
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
    curl_cmd+=( -H "X-DEVIN-ORG: $DEVIN_ORG_ID" )
  fi
  curl_cmd+=( -d @"$tmpfile" )

  "${curl_cmd[@]}"
  rm -f "$tmpfile"
else
  echo "DEVIN_API_KEY not set; skipping Devin assign call."
fi

if [ -n "${LINEAR_API_KEY:-}" ]; then
  echo "Assigning via Linear GraphQL directly (set DEVIN_LINEAR_USER_ID)..."
  if [ -z "${DEVIN_LINEAR_USER_ID:-}" ]; then
    echo "Please set DEVIN_LINEAR_USER_ID to the Linear user id representing Devin."
    exit 1
  fi
  # Linear API keys are sent as the raw Authorization header value.
  # Normalize values so both "lin_api_..." and "Bearer lin_api_..." work.
  LINEAR_AUTH_HEADER="${LINEAR_API_KEY#Bearer }"
  curl -sS -X POST "https://api.linear.app/graphql" \
    -H "Authorization: $LINEAR_AUTH_HEADER" \
    -H "Content-Type: application/json" \
    -d @- <<JSON | jq '.'
{
  "query": "mutation IssueUpdate(\$id:String!, \$assigneeId:String){ issueUpdate(id:\$id, input:{assigneeId:\$assigneeId}){ success } }",
  "variables": {"id": "${ISSUE_ID}", "assigneeId": "${DEVIN_LINEAR_USER_ID}"}
}
JSON
else
  echo "LINEAR_API_KEY not set; skipping direct Linear assignment."
fi
