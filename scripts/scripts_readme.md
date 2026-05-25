# Devin CLI scripts — README

This folder contains small bash scripts that call a Devin HTTP API for common workflows (setup, sessions, scheduled sessions, PR reviews, Linear assignment, and session status).

Prerequisites
- `curl` (with HTTP/2 & streaming support)
- `jq` (for JSON parsing)
- `bash` (Linux/macOS, or Git Bash / WSL on Windows). PowerShell can run these too but WSL/Git Bash is recommended.
- Network access to your Devin server (`DEVIN_BASE_URL`).

Make scripts executable (on Unix-like shells):
```bash
chmod +x scripts/*.sh
```

Security
- Do not store secrets in source control. Use environment variables or OS keychain.

Global environment variables (commonly used)
- `DEVIN_BASE_URL` — base URL for Devin API (e.g. https://devin.example.com)
- `DEVIN_BASE_URL` — base URL for Devin API (e.g. https://devin.example.com). Defaults to `https://api.devin.ai/v3` when not set.
- `DEVIN_API_KEY` — API key for normal operations
- `DEVIN_ADMIN_TOKEN` — admin token (for setup tasks)
- `GITHUB_TOKEN` — GitHub personal access token (optional, for integration)
- `LINEAR_API_KEY` — Linear API key (optional)
- `DEVIN_ORG_ID` — optional organization id; when set the scripts use org-scoped endpoints under `/organizations/{org_id}/...` and send `X-DEVIN-ORG` header.

Scripts

- `setup_devin.sh`
  - Purpose: create an API key and configure GitHub / Linear integrations.
  - Required: `DEVIN_BASE_URL`, `DEVIN_ADMIN_TOKEN`
  - Optional: `GITHUB_TOKEN`, `LINEAR_API_KEY`, `REPO`, `WEBHOOK_URL`, `LINEAR_WORKSPACE_ID`
  - Example:
    ```bash
    DEVIN_BASE_URL=https://devin.example.com \
    DEVIN_ADMIN_TOKEN=admintoken \
    GITHUB_TOKEN=ghp_xxx \
    REPO=owner/repo \
    ./scripts/setup_devin.sh
    ```

- `devin_session.sh`
  - Purpose: create a session, optionally send a message, and stream the response.
  - Required: `DEVIN_BASE_URL`, `DEVIN_API_KEY`
  - Optional: `MESSAGE`, `SESSION_TITLE`, `METADATA_JSON`
  - Example:
    ```bash
    export DEVIN_BASE_URL=https://devin.example.com
    export DEVIN_API_KEY=sk_...
    MESSAGE="Summarize PR #12" ./scripts/devin_session.sh
    ```

- `pr_review.sh`
  - Purpose: request a PR review from Devin and poll for results.
  - Required: `DEVIN_BASE_URL`, `DEVIN_API_KEY`
  - Optional: `REPO` (defaults to `owner/REPO`), `PR_NUMBER` (defaults to `1`)
  - Example:
    ```bash
    DEVIN_BASE_URL=https://devin.example.com \
    DEVIN_API_KEY=sk_... \
    REPO=owner/repo PR_NUMBER=42 ./scripts/pr_review.sh
    ```

- `create_schedule.sh`
  - Purpose: create a scheduled Devin session via the v3 schedules API.
  - Required: `DEVIN_API_KEY`, `DEVIN_ORG_ID`, `SCHEDULE_NAME`, `PROMPT`
  - Optional: `DEVIN_BASE_URL`, `SCHEDULE_TYPE` (`recurring` or `one_time`), `FREQUENCY`, `SCHEDULED_AT`, `AGENT`, `NOTIFY_ON`, `INTERVAL_COUNT`, `BYPASS_APPROVAL`, `PLAYBOOK_ID`, `CREATE_AS_USER_ID`, `SLACK_CHANNEL_ID`, `SLACK_TEAM_ID`, `TARGET_DEVIN_ID`, `TAGS_JSON`
  - Notes:
    - Recurring schedules require `FREQUENCY` with a cron expression such as `0 9 * * 1-5`.
    - One-time schedules require `SCHEDULED_AT` with a future ISO 8601 timestamp such as `2026-03-01T09:00:00Z`.
    - The backing API requires `ManageOrgSchedules` permission for the organization.
  - Example (recurring):
    ```bash
    DEVIN_ORG_ID=org_123 \
    DEVIN_API_KEY=cog_... \
    SCHEDULE_NAME="Weekday triage" \
    PROMPT="Review open bugs and summarize anything urgent." \
    FREQUENCY="0 9 * * 1-5" \
    TAGS_JSON='["scheduled","triage"]' \
    ./scripts/create_schedule.sh
    ```
  - Example (one-time):
    ```bash
    DEVIN_ORG_ID=org_123 \
    DEVIN_API_KEY=cog_... \
    SCHEDULE_NAME="Quarterly dependency audit" \
    PROMPT="Audit dependencies and open follow-up tasks for anything risky." \
    SCHEDULE_TYPE=one_time \
    SCHEDULED_AT="2026-09-01T15:00:00Z" \
    ./scripts/create_schedule.sh
    ```

- `assign_linear.sh`
  - Purpose: request Devin to assign a Linear issue to itself, or assign directly via Linear GraphQL.
  - Required: `ISSUE_ID` (Linear issue id)
  - Optional: `DEVIN_API_KEY` (to call Devin), `LINEAR_API_KEY` and `DEVIN_LINEAR_USER_ID` (to call Linear directly)
  - Note: when calling Linear directly, send the raw Linear API key in `LINEAR_API_KEY` (no `Bearer ` prefix). The script also strips a leading `Bearer ` automatically if present.
  - Example (via Devin):
    ```bash
    ISSUE_ID=abc123 DEVIN_API_KEY=sk_... DEVIN_BASE_URL=https://devin.example.com ./scripts/assign_linear.sh
    ```

- `session_status.sh`
  - Purpose: fetch session status and request a short human-friendly summary.
  - Required: `DEVIN_BASE_URL`, `DEVIN_API_KEY`, `SESSION_ID`
  - Example:
    ```bash
    DEVIN_BASE_URL=https://devin.example.com DEVIN_API_KEY=sk_... SESSION_ID=xyz ./scripts/session_status.sh
    ```

Windows / PowerShell notes
- In PowerShell you can set env vars for the session like:
  ```powershell
  $env:DEVIN_BASE_URL = 'https://devin.example.com'
  $env:DEVIN_API_KEY = 'sk_...'
  ./scripts/devin_session.sh
  ```
- For best compatibility use Git Bash or WSL if available. Convert scripts to PowerShell (`.ps1`) if you prefer native PowerShell tooling.

Further customization
- Edit the scripts to match your Devin API routes or add authentication methods (keychain, oauth).
- Consider converting to a small Python/Node CLI for richer UX and cross-platform packaging.

Support
- If the scripts fail, run them with `bash -x` for debugging, and ensure `jq` is installed for JSON parsing.
