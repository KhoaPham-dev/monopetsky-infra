#!/usr/bin/env bash
# run-backup.sh — executed by supercronic on BACKUP_SCHEDULE.
#
# Behaviour:
#   1. Runs pg_dump | gzip -> /backups/backup-<ISO>.sql.gz
#   2. On SUCCESS:
#      a. Writes UTC ISO-8601 timestamp to /backups/.last-success
#      b. Prunes backup-*.sql.gz and manual-*.sql.gz older than BACKUP_RETENTION_DAYS
#   3. On FAILURE:
#      a. Removes the partial backup file (if created)
#      b. Emits a structured JSON error log line to stderr
#      c. If BACKUP_ALERT_WEBHOOK_URL is set, POSTs a JSON alert payload to it
#      d. Exits non-zero so supercronic records the failure
#
# Environment (all injected by docker-compose):
#   PGHOST / PGPORT / PGUSER / PGPASSWORD / PGDATABASE  — pg_dump connection
#   BACKUP_RETENTION_DAYS  — integer days; files older than this are pruned (default: 14)
#   BACKUP_ALERT_WEBHOOK_URL — optional; POST target on failure (empty = no-op)
#
# NOTE: PGPASSWORD is consumed by pg_dump via the environment — it is never
#       echoed, printed, or interpolated into a string in this script.

set -euo pipefail

# ── Helpers ───────────────────────────────────────────────────────────────────

log_info() {
    printf '{"level":"info","service":"db-backup","msg":"%s","ts":"%s"}\n' \
        "$1" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}

log_error() {
    printf '{"level":"error","service":"db-backup","msg":"%s","exitCode":%d,"ts":"%s"}\n' \
        "$1" "${2:-1}" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >&2
}

# ── Setup ─────────────────────────────────────────────────────────────────────

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_FILE="/backups/backup-${TIMESTAMP}.sql.gz"
RETENTION="${BACKUP_RETENTION_DAYS:-14}"

log_info "backup started; file=${BACKUP_FILE} retention=${RETENTION}d"

# ── pg_dump ───────────────────────────────────────────────────────────────────
# set -o pipefail (active) propagates pg_dump's exit code through the pipe.
# On failure the `if` branch captures it; .last-success is NOT written.

if pg_dump --no-owner --no-privileges | gzip > "${BACKUP_FILE}"; then
    # ── SUCCESS ───────────────────────────────────────────────────────────────

    # Write ISO-8601 UTC success marker. Backend reads this to determine health.
    date -u +%Y-%m-%dT%H:%M:%SZ > /backups/.last-success

    FSIZE="$(stat -c '%s' "${BACKUP_FILE}" 2>/dev/null || echo 0)"
    log_info "backup succeeded; file=${BACKUP_FILE} sizeBytes=${FSIZE}"

    # Retention pruning — failures here are logged but do not abort the run,
    # and the already-written .last-success is not affected.
    find /backups -name 'backup-*.sql.gz'  -mtime +"${RETENTION}" -delete || \
        log_error "retention prune failed for backup-*.sql.gz" 1
    find /backups -name 'manual-*.sql.gz'  -mtime +"${RETENTION}" -delete || \
        log_error "retention prune failed for manual-*.sql.gz" 1

    log_info "retention prune complete; threshold=${RETENTION}d"

else
    # ── FAILURE ───────────────────────────────────────────────────────────────
    EXIT_CODE=$?

    # Remove any partial / zero-byte file left by the failed pipeline.
    rm -f "${BACKUP_FILE}"

    log_error "backup failed" "${EXIT_CODE}"

    # Webhook alert — no-op when BACKUP_ALERT_WEBHOOK_URL is unset or empty.
    if [ -n "${BACKUP_ALERT_WEBHOOK_URL:-}" ]; then
        NOW_ISO="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        PAYLOAD="{\"service\":\"db-backup\",\"status\":\"failed\",\"timestamp\":\"${NOW_ISO}\",\"exitCode\":${EXIT_CODE}}"
        # Failures in curl must not crash the container — use || true.
        curl -fsS -X POST \
            -H 'Content-Type: application/json' \
            -d "${PAYLOAD}" \
            "${BACKUP_ALERT_WEBHOOK_URL}" || true
    fi

    exit "${EXIT_CODE}"
fi
