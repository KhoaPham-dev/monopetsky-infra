# postgres:16-alpine — digest resolved 2026-07-06 via `docker buildx imagetools inspect postgres:16-alpine`
# Bump BOTH tag and digest together when upgrading.
FROM postgres:16-alpine@sha256:e013e867e712fec275706a6c51c966f0bb0c93cfa8f51000f85a15f9865a28cb

# Install bash (for pipefail in run-backup.sh) and curl (for webhook alerts).
RUN apk add --no-cache bash curl

# ── Supercronic ────────────────────────────────────────────────────────────────
# Container-native cron daemon with structured logging + graceful SIGTERM.
# See: https://github.com/aptible/supercronic/releases/tag/v0.2.33
# SHA256 values MUST be verified against the GitHub release page when bumping
# SUPERCRONIC_VERSION.
ARG SUPERCRONIC_VERSION=v0.2.33
ARG SUPERCRONIC_SHA256_AMD64=71b0d58cc53f76db3ab2539e741f41e5c5eb9519b0fa39b9d3b36f13b1a0a32b
ARG SUPERCRONIC_SHA256_ARM64=e0f0e4cb0cb26af41f8b1bef4f4baad3bcfb63b54bc19ac7c0ba8e7bd27fbe26

RUN set -eux; \
    ARCH="$(uname -m)"; \
    case "${ARCH}" in \
        x86_64)  BIN="supercronic-linux-amd64"; SHA256="${SUPERCRONIC_SHA256_AMD64}" ;; \
        aarch64) BIN="supercronic-linux-arm64"; SHA256="${SUPERCRONIC_SHA256_ARM64}" ;; \
        *) echo "Unsupported architecture: ${ARCH}" >&2; exit 1 ;; \
    esac; \
    wget -qO /usr/local/bin/supercronic \
        "https://github.com/aptible/supercronic/releases/download/${SUPERCRONIC_VERSION}/${BIN}"; \
    echo "${SHA256}  /usr/local/bin/supercronic" | sha256sum -c -; \
    chmod +x /usr/local/bin/supercronic; \
    mkdir -p /etc/supercronic

# ── Backup scripts ─────────────────────────────────────────────────────────────
# Build context is the repo root; paths below are relative to it.
COPY scripts/run-backup.sh /usr/local/bin/run-backup.sh
COPY docker/db-backup/entrypoint.sh /entrypoint.sh
RUN chmod +x /usr/local/bin/run-backup.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
