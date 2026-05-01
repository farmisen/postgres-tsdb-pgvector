# postgres-tsdb-pgvector

A PostgreSQL container image that combines:

- **PostgreSQL 18** + **TimescaleDB** — via Fly's [`flyio/postgres-flex-timescaledb:18.1`](https://hub.docker.com/r/flyio/postgres-flex-timescaledb) base, inheriting Fly's `postgres-flex` runtime (replication-aware, with the entrypoint Fly Machines expect).
- **pgvector** — built from source against the base image's PG18 headers. Pinned via the `PGVECTOR_VERSION` build arg (default: `v0.8.2`).

Published to **`ghcr.io/farmisen/postgres-tsdb-pgvector`**.

The image is intended for [Fly.io](https://fly.io) Postgres deployments — its base image's entrypoint is built around Fly Machines' clustering and config conventions. It will run anywhere Docker runs, but you'd be fighting an entrypoint not designed for your environment.

## Usage on Fly

```bash
fly deploy \
  --image ghcr.io/farmisen/postgres-tsdb-pgvector:pg18-pgvector-v0.8.2-<sha> \
  --app <your-fly-postgres-app>
```

Pin the **versioned** tag (`:pg18-pgvector-<PGVECTOR_VERSION>-<short-sha>`) for reproducibility. `:latest` is fine in dev, but production rolling restarts deserve an immutable reference.

## Tags published

Each successful build pushes two tags:

| Tag | Purpose |
|---|---|
| `:latest` | Floating, always points at the most recent successful build. |
| `:pg18-pgvector-<PGVECTOR_VERSION>-<short-sha>` | Reproducible. Example: `:pg18-pgvector-v0.8.2-046aac2`. |

## How rebuilds happen

[`.github/workflows/build.yml`](.github/workflows/build.yml) builds and publishes to GHCR on:

1. **`push` to `main`** when the `Dockerfile` or the workflow file itself changes. README edits do not trigger rebuilds — only inputs that affect the image content do.
2. **`workflow_dispatch`** (manual trigger from the Actions tab). Optionally accepts a `pgvector_version` input so you can rebuild against a different pgvector tag without editing the Dockerfile — useful for emergency CVE response.

There is **no scheduled trigger**. Base-image security updates from Fly require either a manual dispatch or a deliberate Dockerfile bump. Rebuild against a known-good upstream, not whatever was published overnight.

## Building locally

```bash
docker build --platform linux/amd64 -t pg-tsdb-pgvector-test .
```

On Apple Silicon, `--platform linux/amd64` triggers Rosetta/QEMU emulation — slower than native, but fine for a build smoke-check. The image is amd64-only on purpose because Fly Postgres machines (`shared-cpu-*x`, `performance-*x`) all run amd64.

For local Postgres development with the same extensions, use an upstream `timescale/timescaledb` (or `timescale/timescaledb-ha`) image in `docker-compose.yml`. This GHCR image is a Fly-deploy artifact, not a developer convenience image.

## Updating versions

| What | How |
|---|---|
| Bump pgvector | Edit `ARG PGVECTOR_VERSION=` in the Dockerfile **and** the matching `version=` default in the workflow's "Resolve pgvector version" step. Both must agree — CI's "Verify default matches Dockerfile" step fails closed if they drift. (`workflow_dispatch` with an explicit `pgvector_version` input intentionally bypasses the check, so an emergency rebuild can pin a different version without editing files.) |
| Bump base image (PG / TimescaleDB) | Edit the `FROM flyio/postgres-flex-timescaledb:<tag>` line in the Dockerfile. Also update `postgresql-server-dev-<N>` in the same RUN step to match the new PG major. |
| Bump base image patch only (e.g., `:18.1` → `:18.2`) | Same line, same edit. |

After any version bump, merge to `main` to publish a fresh build.

## Troubleshooting

**Build fails on `apt-get install postgresql-server-dev-18`:** the base image's `apt` repos may have moved. Check the [`fly-apps/postgres-flex` repo](https://github.com/fly-apps/postgres-flex) for breaking changes.

**Image pushes but Fly deploy can't pull:** verify the GHCR package is **public**. New GHCR packages start as private; flip via the package's settings page on GitHub. `GITHUB_TOKEN` can publish but cannot change visibility — it's a one-time UI step.

**`pgvector` extension not found at runtime:** the build succeeded but `make install` may have written to a path PG18 doesn't search. Re-run with `--progress=plain` and confirm the `make install` step printed an `install: ... vector.so` line targeting `lib/postgresql/`.

## License

[MIT](LICENSE).
