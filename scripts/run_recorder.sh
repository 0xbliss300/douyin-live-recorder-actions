#!/usr/bin/env bash
set -euo pipefail

REMOTE="${GDRIVE_REMOTE_NAME:-gdrive}:${GDRIVE_FOLDER:-DouyinLiveRecordings}"
DURATION_MINUTES="${DURATION_MINUTES:-340}"
EVENT_NAME="${EVENT_NAME:-schedule}"
DOWNLOAD_DIR="$(pwd)/recorder/downloads"

mkdir -p "$DOWNLOAD_DIR"

START_TS=$(date +%s)
MAX_SECONDS=$((DURATION_MINUTES * 60))
END_TS=$((START_TS + MAX_SECONDS))

echo "[$(date '+%F %T %Z')] Starting DouyinLiveRecorder (event=${EVENT_NAME}, max=${DURATION_MINUTES}m)..."

remux_completed_ts() {
  local min_age_args=("$@")
  local count=0
  while IFS= read -r -d '' ts_file; do
    mp4_file="${ts_file%.ts}.mp4"
    if ffmpeg -nostdin -hide_banner -loglevel error -y -i "$ts_file" -c copy -movflags +faststart "$mp4_file" >/dev/null 2>&1; then
      rm -f "$ts_file"
      count=$((count + 1))
    else
      rm -f "$mp4_file"
    fi
  done < <(find "$DOWNLOAD_DIR" -type f -name '*.ts' "${min_age_args[@]}" -print0 2>/dev/null)
  if [ "$count" -gt 0 ]; then
    echo "[$(date '+%F %T %Z')] Remuxed ${count} segment(s) to mp4."
  fi
}

# Start periodic uploader in background: only moves files untouched for >= 2 minutes
(
  while true; do
    sleep 180
    if [ -d "$DOWNLOAD_DIR" ] && [ -n "$(find "$DOWNLOAD_DIR" -type f -mmin +2 2>/dev/null | head -n 1)" ]; then
      remux_completed_ts -mmin +2
      echo "[$(date '+%F %T %Z')] Syncing completed segments to cloud..."
      rclone move "$DOWNLOAD_DIR" "$REMOTE" \
        --min-age 2m \
        --transfers 2 \
        --retries 3 \
        --delete-empty-src-dirs \
        --quiet >/dev/null 2>&1 || true
      echo "[$(date '+%F %T %Z')] Sync cycle finished."
    fi
  done
) &
SYNC_PID=$!

start_recorder() {
  (
    cd recorder
    exec python -u main.py >/dev/null 2>&1
  ) &
  REC_PID=$!
}

# Start DouyinLiveRecorder silently to avoid exposing streamer names in public logs
start_recorder

cleanup() {
  echo "[$(date '+%F %T %Z')] Stopping recorder gracefully..."
  kill -INT "$REC_PID" 2>/dev/null || true
  # Also send SIGINT to ffmpeg so active TS/MP4 segments close cleanly
  pkill -INT -f ffmpeg 2>/dev/null || true

  for _ in $(seq 1 30); do
    if ! kill -0 "$REC_PID" 2>/dev/null; then
      break
    fi
    sleep 1
  done

  kill -TERM "$REC_PID" 2>/dev/null || true
  kill "$SYNC_PID" 2>/dev/null || true
  wait "$REC_PID" 2>/dev/null || true
  wait "$SYNC_PID" 2>/dev/null || true

  # Wait briefly for any final ts->mp4 remuxing
  sleep 5

  # Remux any remaining .ts segments to directly playable .mp4 before uploading
  remux_completed_ts

  echo "[$(date '+%F %T %Z')] Uploading remaining recordings to cloud..."
  rclone move "$DOWNLOAD_DIR" "$REMOTE" \
    --transfers 2 \
    --retries 3 \
    --delete-empty-src-dirs \
    --quiet >/dev/null 2>&1 || true
  echo "[$(date '+%F %T %Z')] Done."
}

trap cleanup EXIT INT TERM

# Monitor loop with auto-restart watchdog:
# stop when max duration reached, or at 05:55 CST on scheduled runs
while true; do
  NOW_TS=$(date +%s)
  if [ "$NOW_TS" -ge "$END_TS" ]; then
    echo "[$(date '+%F %T %Z')] Reached configured duration (${DURATION_MINUTES}m)."
    break
  fi

  if [ "$EVENT_NAME" = "schedule" ]; then
    HHMM=$(date +%H%M)
    # Stop at 05:55 Beijing time to leave 5 minutes for final remux & upload before 06:00
    if [ "$HHMM" -ge 555 ] && [ "$HHMM" -lt 1200 ]; then
      echo "[$(date '+%F %T %Z')] Reached 05:55 CST cutoff for scheduled run."
      break
    fi
  fi

  # Watchdog: if main.py crashed unexpectedly, restart after 10s
  if ! kill -0 "$REC_PID" 2>/dev/null; then
    echo "[$(date '+%F %T %Z')] Recorder process exited unexpectedly. Restarting in 10s..."
    sleep 10
    start_recorder
  fi

  sleep 20
done
