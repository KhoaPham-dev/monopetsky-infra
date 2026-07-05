#!/bin/sh
# entrypoint.sh — generates a supercronic crontab from BACKUP_SCHEDULE and
# starts supercronic (exec). SIGTERM is forwarded to the running job,
# preventing torn pg_dump outputs.
#
# Process reaping: supercronic runs with -no-reap. Zombie reaping is delegated
# to a real init (tini) injected by `init: true` on the compose service. This
# avoids supercronic's PID-1 reaper, which fails to fork-exec on some container
# runtimes and crash-loops the container. -no-reap also makes the image safe to
# run bare (as PID 1) without crashing.
#
# Environment:
#   BACKUP_SCHEDULE  cron expression (default: "0 2 * * *" = 02:00 UTC daily)

set -eu

SCHEDULE="${BACKUP_SCHEDULE:-0 2 * * *}"
CRONTAB="/etc/supercronic/backup.crontab"

printf '%s /usr/local/bin/run-backup.sh\n' "${SCHEDULE}" > "${CRONTAB}"

printf '{"level":"info","service":"db-backup","msg":"starting supercronic","schedule":"%s"}\n' "${SCHEDULE}"

exec supercronic -no-reap "${CRONTAB}"
