#!/usr/bin/env bash
set -eu
{ set -o pipefail; } 2>/dev/null || true

# Usage: export DEVIN_API_KEY and DEVIN_ORG_ID, then set schedule fields and run.
# Permission required: ManageOrgSchedules on the target organization.

DEVIN_BASE_URL="${DEVIN_BASE_URL:-https://api.devin.ai/v3}"

if [ -z "${DEVIN_API_KEY:-}" ]; then
  echo "Please export DEVIN_API_KEY before running."
  exit 1
fi

if [ -z "${DEVIN_ORG_ID:-}" ]; then
  echo "Please export DEVIN_ORG_ID before running."
  exit 1
fi

if [ -z "${SCHEDULE_NAME:-}" ]; then
  echo "Please set SCHEDULE_NAME to the schedule name."
  exit 1
fi

if [ -z "${PROMPT:-}" ]; then
  echo "Please set PROMPT to the session instructions."
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "This script requires jq to build JSON payloads."
  exit 1
fi

SCHEDULE_TYPE="${SCHEDULE_TYPE:-recurring}"
AGENT="${AGENT:-devin}"
NOTIFY_ON="${NOTIFY_ON:-failure}"
INTERVAL_COUNT="${INTERVAL_COUNT:-1}"
BYPASS_APPROVAL="${BYPASS_APPROVAL:-false}"
SCHEDULED_AT="${SCHEDULED_AT:-$(date -u -d '+30 seconds' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v+30S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null)}"
TAGS_JSON="${TAGS_JSON:-null}"

case "$SCHEDULE_TYPE" in
  recurring)
    if [ -z "${FREQUENCY:-}" ]; then
      echo "Recurring schedules require FREQUENCY (cron expression), e.g. '0 9 * * 1-5'."
      exit 1
    fi
    ;;
  one_time)
    if [ -z "${SCHEDULED_AT:-}" ]; then
      echo "One-time schedules require SCHEDULED_AT in ISO 8601 format, e.g. 2026-03-01T09:00:00Z."
      exit 1
    fi
    ;;
  *)
    echo "Invalid SCHEDULE_TYPE: $SCHEDULE_TYPE. Expected 'recurring' or 'one_time'."
    exit 1
    ;;
esac

case "$AGENT" in
  devin|data_analyst) ;;
  *)
    echo "Invalid AGENT: $AGENT. Expected 'devin' or 'data_analyst'."
    exit 1
    ;;
esac

case "$NOTIFY_ON" in
  always|failure|never) ;;
  *)
    echo "Invalid NOTIFY_ON: $NOTIFY_ON. Expected 'always', 'failure', or 'never'."
    exit 1
    ;;
esac

case "$BYPASS_APPROVAL" in
  true|false) ;;
  *)
    echo "Invalid BYPASS_APPROVAL: $BYPASS_APPROVAL. Expected 'true' or 'false'."
    exit 1
    ;;
esac

if ! printf '%s' "$INTERVAL_COUNT" | jq -e '. | numbers and . >= 1' >/dev/null 2>&1; then
  echo "INTERVAL_COUNT must be an integer greater than or equal to 1."
  exit 1
fi

if [ "$TAGS_JSON" != "null" ] && ! printf '%s' "$TAGS_JSON" | jq -e 'type == "array"' >/dev/null 2>&1; then
  echo "TAGS_JSON must be a JSON array, e.g. '[\"scheduled\",\"daily\"]'."
  exit 1
fi

TMPBODY=$(mktemp)
jq -n \
  --arg name "$SCHEDULE_NAME" \
  --arg prompt "$PROMPT" \
  --arg schedule_type "$SCHEDULE_TYPE" \
  --arg agent "$AGENT" \
  --arg notify_on "$NOTIFY_ON" \
  --arg frequency "${FREQUENCY:-}" \
  --arg scheduled_at "${SCHEDULED_AT:-}" \
  --arg playbook_id "${PLAYBOOK_ID:-}" \
  --arg create_as_user_id "${CREATE_AS_USER_ID:-}" \
  --arg slack_channel_id "${SLACK_CHANNEL_ID:-}" \
  --arg slack_team_id "${SLACK_TEAM_ID:-}" \
  --arg target_devin_id "${TARGET_DEVIN_ID:-}" \
  --argjson interval_count "$INTERVAL_COUNT" \
  --argjson bypass_approval "$BYPASS_APPROVAL" \
  --argjson tags "$TAGS_JSON" \
  '
  {
    name: $name,
    prompt: $prompt,
    schedule_type: $schedule_type,
    agent: $agent,
    notify_on: $notify_on,
    interval_count: $interval_count,
    bypass_approval: $bypass_approval
  }
  + (if $schedule_type == "recurring" then {frequency: $frequency} else {scheduled_at: $scheduled_at} end)
  + (if $playbook_id != "" then {playbook_id: $playbook_id} else {} end)
  + (if $create_as_user_id != "" then {create_as_user_id: $create_as_user_id} else {} end)
  + (if $slack_channel_id != "" then {slack_channel_id: $slack_channel_id} else {} end)
  + (if $slack_team_id != "" then {slack_team_id: $slack_team_id} else {} end)
  + (if $target_devin_id != "" then {target_devin_id: $target_devin_id} else {} end)
  + (if $tags != null then {tags: $tags} else {} end)
  ' >"$TMPBODY"

echo "Creating schedule in org $DEVIN_ORG_ID..."
resp=$(curl -sS -w "\n%{http_code}" -X POST "$DEVIN_BASE_URL/organizations/$DEVIN_ORG_ID/schedules" \
  -H "Authorization: Bearer $DEVIN_API_KEY" \
  -H "Content-Type: application/json" \
  -H "X-DEVIN-ORG: $DEVIN_ORG_ID" \
  -d @"$TMPBODY")
rm -f "$TMPBODY"

http_code=$(echo "$resp" | tail -n1)
body=$(echo "$resp" | sed '$d')

if [ "$http_code" != "200" ]; then
  echo "Failed to create schedule (HTTP $http_code)."
  echo "$body" | jq '.' 2>/dev/null || echo "$body"
  exit 1
fi

echo "Schedule created successfully:"
echo "$body" | jq '.'
