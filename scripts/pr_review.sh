#!/usr/bin/env bash
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: export DEVIN_API_KEY and DEVIN_ORG_ID, set GITHUB_OWNER, GITHUB_REPO, and PR_NUMBER to trigger a PR review.
# Example: export DEVIN_API_KEY="cog_..." DEVIN_ORG_ID="org-..." GITHUB_OWNER="owner" GITHUB_REPO="repo" PR_NUMBER="42" && bash pr_review.sh

DEVIN_BASE_URL="${DEVIN_BASE_URL:-https://api.devin.ai/v3}"

if [ -z "${DEVIN_API_KEY:-}" ]; then
  echo "Please export DEVIN_API_KEY before running."
  exit 1
fi

if [ -z "${DEVIN_ORG_ID:-}" ]; then
  echo "Please export DEVIN_ORG_ID before running."
  exit 1
fi

if [ -z "${GITHUB_OWNER:-}" ]; then
  echo "Please set GITHUB_OWNER to the repository owner."
  exit 1
fi

if [ -z "${GITHUB_REPO:-}" ]; then
  echo "Please set GITHUB_REPO to the repository name."
  exit 1
fi

if [ -z "${PR_NUMBER:-}" ]; then
  echo "Please set PR_NUMBER to the pull request number."
  exit 1
fi

PR_URL="https://github.com/$GITHUB_OWNER/$GITHUB_REPO/pull/$PR_NUMBER"

echo "Triggering PR review for $PR_URL..."

resp=$(
  curl -sS -w "\n%{http_code}" -X POST "$DEVIN_BASE_URL/organizations/$DEVIN_ORG_ID/pr-reviews" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
    -d @- <<JSON
{
  "pr_url": "$PR_URL"
}
JSON
)

http_code=$(echo "$resp" | tail -n1)
body=$(echo "$resp" | sed '$d')

if [ "$http_code" != "200" ]; then
  echo "Failed to trigger review (HTTP $http_code):"
  echo "$body" | jq '.' 2>/dev/null || echo "$body"
  exit 1
fi

echo "Review triggered successfully:"
echo "$body" | jq '.'
echo ""
echo "Status details:"
jq -r '"  Repo: \(.repo_path)\n  PR #: \(.pr_number)\n  Status: \(.status)\n  Commit SHA: \(.commit_sha)\n  Created: \(.created_at)"' <<< "$body"

echo "Triggering PR review for $PR_URL..."

resp=$(
  curl -sS -w "\n%{http_code}" -X POST "$DEVIN_BASE_URL/organizations/$DEVIN_ORG_ID/pr-reviews" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
    -d @- <<JSON
{
  "pr_url": "$PR_URL"
}
JSON
)

http_code=$(echo "$resp" | tail -n1)
body=$(echo "$resp" | sed '$d')

if [ "$http_code" != "200" ]; then
  echo "Failed to trigger review (HTTP $http_code):"
  echo "$body" | jq '.' 2>/dev/null || echo "$body"
  exit 1
fi

echo "Review triggered successfully:"
echo "$body" | jq '.'
echo ""
echo "Status details:"
jq -r '"  Repo: \(.repo_path)\n  PR #: \(.pr_number)\n  Status: \(.status)\n  Commit SHA: \(.commit_sha)\n  Created: \(.created_at)"' <<< "$body"
