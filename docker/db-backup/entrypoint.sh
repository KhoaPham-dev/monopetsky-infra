#!/bin/sh
# entrypoint.sh — generates a supercronic crontab from BACKUP_SCHEDULE and
# starts supercronic as PID 1 (exec). SIGTERM is forwarded to the running job,
# preventing torn pg_dump outputs.
#
# Environment:
#   BACKUP_SCHEDULE  cron expression (default: "0 2 * * *" = 02:00 UTC daily)

set -eu

SCHEDULE="${BACKUP_SCHEDULE:-0 2 * * *}"
CRONTAB="/etc/supercronic/backup.crontab"

printf '%s /usr/local/bin/run-backup.sh\n' "${SCHEDULE}" > "${CRONTAB}"

printf '{"level":"info","service":"db-backup","msg":"starting supercronic","schedule":"%s"}\n' "${SCHEDULE}"

exec supercronic "${CRONTAB}"
