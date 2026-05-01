# PostgreSQL with TimescaleDB and pgvector — Fly's postgres-flex-timescaledb
# base with pgvector layered on top. Published to
# ghcr.io/farmisen/postgres-tsdb-pgvector.
#
# Base image: flyio/postgres-flex-timescaledb:18.1 (PG18 + TimescaleDB).
# pgvector:   built from source against the base image's PG18 headers.
#
# Build:    docker build --platform linux/amd64 -t pg-tsdb-pgvector-test .
# Publish:  see .github/workflows/build.yml

FROM flyio/postgres-flex-timescaledb:18.1

# OCI labels — these control how GHCR links the package to a source repo
# and what shows up in `docker inspect`. `image.source` is the canonical
# linkage to this repo; bump when the canonical source moves.
LABEL org.opencontainers.image.source="https://github.com/farmisen/postgres-tsdb-pgvector" \
      org.opencontainers.image.description="PostgreSQL with TimescaleDB and pgvector on Fly's postgres-flex base" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.title="postgres-tsdb-pgvector"

# pgvector tag — override at build time if pinning to a different release:
#   --build-arg PGVECTOR_VERSION=v0.8.x
# Default kept in sync with the workflow's resolver step. Bump deliberately.
ARG PGVECTOR_VERSION=v0.8.2

USER root

# Single RUN for build deps + clone + compile + install + cleanup so the
# image keeps a slim final layer. OPTFLAGS="" follows the pgvector README —
# their Makefile already sets sensible flags; passing empty avoids
# `-march=native` baking host-specific instructions into the image.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
         build-essential \
         git \
         postgresql-server-dev-18 \
    && cd /tmp \
    && git clone --branch ${PGVECTOR_VERSION} --depth 1 https://github.com/pgvector/pgvector.git \
    && cd pgvector \
    && make OPTFLAGS="" \
    && make install \
    && cd / \
    && rm -rf /tmp/pgvector \
    && apt-get purge -y --auto-remove build-essential git postgresql-server-dev-18 \
    && rm -rf /var/lib/apt/lists/*

# Inherit the base image's USER (root). postgres-flex's entrypoint expects
# to start as root and manages user switching for clustering/repmgr ops —
# pinning USER postgres here would break startup. Verified: base image
# `flyio/postgres-flex-timescaledb:18.1` runs as uid=0.
