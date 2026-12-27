#!/usr/bin/env bash
# Send a nest job to Kerflo, wait for it to finish, and save the layout.
# Needs curl and jq.
#
#   export KERFLO_API_KEY=your-key-here
#   bash curl/nest.sh
set -euo pipefail

API_URL="${KERFLO_API_URL:-https://api.kerflo.com}"
: "${KERFLO_API_KEY:?Set KERFLO_API_KEY first. Get a free key at https://kerflo.com/sign-in}"
SAMPLES="$(cd "$(dirname "$0")/../samples" && pwd)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Runs curl with your key, and prints the API's message if it refuses.
# The key is read from a pipe, so it never shows in the list of running programs.
call() {
  curl --silent --show-error --fail-with-body \
    --header @<(echo "Authorization: Bearer $KERFLO_API_KEY") "$@" ||
    { jq -r '.error.message? // empty' "$WORK/reply.json" >&2 2>/dev/null; exit 1; }
}

base64 < "$SAMPLES/bracket.dxf" | tr -d '\n' > "$WORK/bracket"
base64 < "$SAMPLES/gusset.dxf" | tr -d '\n' > "$WORK/gusset"

# Offcuts are filled first. New sheets are used only for what is left.
jq -n --rawfile bracket "$WORK/bracket" --rawfile gusset "$WORK/gusset" '{
  units: "mm",
  spacing: 3,
  time_limit_seconds: 10,
  parts: [
    { id: "bracket", quantity: 12, geometry: { format: "dxf", encoding: "base64", content: $bracket } },
    { id: "gusset", quantity: 8, geometry: { format: "dxf", encoding: "base64", content: $gusset } }
  ],
  offcuts: [
    { id: "offcut-1", outline: [[0, 0], [800, 0], [800, 250], [500, 250], [500, 500], [0, 500]] }
  ],
  sheets: [{ id: "sheet-1", width: 1000, height: 500, quantity: 1 }]
}' > "$WORK/job.json"

# 1. Submit the job.
call --header "Content-Type: application/json" --data-binary "@$WORK/job.json" \
  --output "$WORK/reply.json" "$API_URL/v1/nest"
JOB_ID="$(jq -r .job_id "$WORK/reply.json")"
echo "Job $JOB_ID accepted"

# 2. Check every five seconds until it finishes.
while STATUS="$(jq -r .status "$WORK/reply.json")"; [[ $STATUS == queued || $STATUS == running ]]; do
  sleep 5
  call --output "$WORK/reply.json" "$API_URL/v1/jobs/$JOB_ID"
done

if [[ $STATUS != completed ]]; then
  jq -r '"Job \(.status): \(.error.message)"' "$WORK/reply.json" >&2
  exit 1
fi

jq -r '(.warnings[] | "\(.part_id): \(.message)"),
  (.metrics | "Placed \(.parts_placed) parts, \(.parts_unplaced) left out, on \(.offcuts_used) offcut and \(.sheets_used) new sheet")' \
  "$WORK/reply.json"

# 3. Download the layout: DXF to cut, SVG to look at.
for KIND in dxf svg; do
  call --output "layout.$KIND" "$API_URL/v1/jobs/$JOB_ID/outputs/$KIND"
  echo "Saved layout.$KIND"
done

echo "Check the preview before cutting"
