#!/usr/bin/env bash
# Robustly enable `pipefail` if supported; otherwise continue without it.
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: export DEVIN_BASE_URL and DEVIN_API_KEY, then run.
# Examples: create session, send message, stream, close.


DEVIN_BASE_URL="${DEVIN_BASE_URL:-https://api.devin.ai/v3}"
if [ -z "${DEVIN_API_KEY:-}" ]; then
  echo "Please export DEVIN_API_KEY before running."
  exit 1
fi

# Optional org scoping: if set, use 'organizations/<id>/' as a path prefix; otherwise no prefix.
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  ORG_PREFIX="organizations/$DEVIN_ORG_ID"
else
  ORG_PREFIX=""
fi

SESSION_TITLE="${SESSION_TITLE:-Ad-hoc session}"
METADATA_JSON="${METADATA_JSON:-{}}"

# Prompt for MESSAGE if not provided; accept piped stdin when available
if [ -z "${MESSAGE:-}" ]; then
  if [ -t 0 ]; then
    read -r -p "Enter prompt: " MESSAGE
    if [ -z "${MESSAGE}" ]; then
      echo "No prompt provided; exiting."
      exit 1
    fi
  else
    MESSAGE=$(cat)
    if [ -z "${MESSAGE}" ]; then
      echo "No prompt provided on stdin; exiting."
      exit 1
    fi
  fi
fi

echo "Creating session..."
# write body to temp file to avoid nested here-doc issues inside command substitution
TMPBODY=$(mktemp)
cat >"$TMPBODY" <<JSON
{
  "title": "$SESSION_TITLE",
  "prompt": "${MESSAGE:-$SESSION_TITLE}",
  "metadata": $METADATA_JSON
}
JSON

URL="$DEVIN_BASE_URL"
if [ -n "${ORG_PREFIX}" ]; then
  URL="$URL/$ORG_PREFIX"
fi
URL="$URL/sessions"
if [ -n "${DEVIN_ORG_ID:-}" ]; then
  resp=$(curl -sS -w "\n%{http_code}" -X POST "$URL" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
    -d @"$TMPBODY")
else
  resp=$(curl -sS -w "\n%{http_code}" -X POST "$URL" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "Content-Type: application/json" \
    -d @"$TMPBODY")
fi
rm -f "$TMPBODY"

# separate body and http code
http_code=$(echo "$resp" | tail -n1)
body=$(echo "$resp" | sed '$d')
SESSION_ID=$(echo "$body" | jq -r '.id // .session_id // empty' 2>/dev/null || true)

if [ -z "${SESSION_ID:-}" ]; then
  echo "Failed to create session (HTTP $http_code)."
  exit 1
fi

echo "Session created: $SESSION_ID"

# session-specific base URL
SESS_URL="$DEVIN_BASE_URL"
if [ -n "${ORG_PREFIX}" ]; then
  SESS_URL="$SESS_URL/$ORG_PREFIX"
fi
SESS_URL="$SESS_URL/sessions/$SESSION_ID"

# Wait for session to be ready before sending messages/streaming
WAIT_SECS=${WAIT_SECS:-30}
echo "Waiting up to $WAIT_SECS seconds for session to become ready..."
ready=0
start_ts=$(date +%s)
while :; do
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
    stat_resp=$(curl -sS -w "\n%{http_code}" -X GET "$SESS_URL/status" \
      -H "Authorization: Bearer $DEVIN_API_KEY" \
      -H "Content-Type: application/json" \
      -H "X-DEVIN-ORG: $DEVIN_ORG_ID")
  else
    stat_resp=$(curl -sS -w "\n%{http_code}" -X GET "$SESS_URL/status" \
      -H "Authorization: Bearer $DEVIN_API_KEY" \
      -H "Content-Type: application/json")
  fi
  stat_code=$(echo "$stat_resp" | tail -n1)
  stat_body=$(echo "$stat_resp" | sed '$d')
  now_ts=$(date +%s)
  elapsed=$((now_ts - start_ts))
  if [ "$stat_code" = "200" ]; then
    # consider ready if body doesn't mention "initializ" or "initialising"
    if ! echo "$stat_body" | grep -qi "initializ"; then
      ready=1
      break
    fi
  fi
  if [ $elapsed -ge $WAIT_SECS ]; then
    break
  fi
  sleep 1
done
if [ "$ready" -ne 1 ]; then
  echo "Warning: session not ready after $WAIT_SECS seconds (status code: ${stat_code:-unknown}). Continuing..."
fi

if [ -n "${MESSAGE:-}" ]; then
  echo "Sending message to session..."
  # Build a JSON body where `message` is a string (v3 expects a string)
  TMPMSG=$(mktemp)
  echo "$MESSAGE" | jq -Rs '{message: .}' >"$TMPMSG"
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
    curl -sS -X POST "$SESS_URL/messages" \
      -H "Authorization: Bearer $DEVIN_API_KEY" \
      -H "Content-Type: application/json" \
      -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
      -d @"$TMPMSG"
  else
    curl -sS -X POST "$SESS_URL/messages" \
      -H "Authorization: Bearer $DEVIN_API_KEY" \
      -H "Content-Type: application/json" \
      -d @"$TMPMSG"
  fi
  rm -f "$TMPMSG"
fi

echo "Streaming response (Ctrl+C to stop)..."
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
  curl -N "$SESS_URL/stream" \
    -H "Authorization: Bearer $DEVIN_API_KEY" \
    -H "X-DEVIN-ORG: $DEVIN_ORG_ID"
else
  curl -N "$SESS_URL/stream" \
    -H "Authorization: Bearer $DEVIN_API_KEY"
fi

echo "To close session run:"
  if [ -n "${DEVIN_ORG_ID:-}" ]; then
  echo "  curl -X POST \"$SESS_URL/close\" -H \"Authorization: Bearer $DEVIN_API_KEY\" -H \"X-DEVIN-ORG: $DEVIN_ORG_ID\""
else
  echo "  curl -X POST \"$SESS_URL/close\" -H \"Authorization: Bearer $DEVIN_API_KEY\""
fi
