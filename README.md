<div align="center">

# iconfigly-infra

**Single-command Docker Compose stack, OpenBao bootstrap, polyglot test runners, and central release orchestration for iconfigly.**

[![Release](https://img.shields.io/badge/release-v4.0.2-A7F175?style=flat-square&labelColor=0e1318)](https://github.com/PathumSandeepa/iconfigly-infra/releases)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose_v2-2496ED?style=flat-square&logo=docker&logoColor=white&labelColor=0e1318)](https://docs.docker.com/compose/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-18-4169E1?style=flat-square&logo=postgresql&logoColor=white&labelColor=0e1318)](https://www.postgresql.org/)
[![OpenBao](https://img.shields.io/badge/OpenBao-2.1.0-000000?style=flat-square&labelColor=0e1318)](https://openbao.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-white?style=flat-square&labelColor=0e1318)](https://opensource.org/licenses/MIT)

[Live Docs](https://pathumsandeepa.github.io/iconfigly-docs/) | [OS Setup Guides](https://pathumsandeepa.github.io/iconfigly-docs/docs#os-matrix) | [Releases](https://github.com/PathumSandeepa/iconfigly-infra/releases)

</div>

---

## Overview

`iconfigly-infra` runs the complete **iconfigly** developer control plane locally with **zero cloud cost** and zero host toolchains required. Sibling repositories are bind-mounted into reproducible containers so macOS, Linux, and Windows (WSL2) developers get identical Go, Node.js, Java, PostgreSQL, OpenBao, and Mailpit environments.

```mermaid
flowchart TB
    Browser["Host Browser / CLI (127.0.0.1)"]
    Browser -->|":3000"| Web["iconfigly-web\n(Next.js 16)"]
    Browser -->|":3001"| Docs["iconfigly-docs\n(Marketing & Docs)"]
    Browser -->|":8080"| API["iconfigly-api\n(Go 1.27 + Workers)"]
    Browser -->|":8200"| Bao["iconfigly-openbao\n(OpenBao 2.1.0)"]
    Browser -->|":8025"| Mail["iconfigly-mailpit\n(SMTP UI)"]

    Web -->|"API_URL"| API
    API --> PG[("iconfigly-postgres\n(PostgreSQL 18)")]
    API --> Bao
    API -->|":1025"| Mail
    Init["openbao-init\n(one-shot bootstrap)"] --> Bao
    Init --> PG
```

---

## Services & Ports

All host bindings listen strictly on `127.0.0.1` to prevent unintended network exposure.

### Core Stack (`docker compose up -d`)

| Service | Container | Port(s) | Image | Role |
| :--- | :--- | :--- | :--- | :--- |
| `web` | `iconfigly-web` | `3000` | `node:26-bookworm-slim` | Control plane console with hot reload |
| `docs` | `iconfigly-docs` | `3001` | `node:26-bookworm-slim` | Docs & product site with Turbopack |
| `api` | `iconfigly-api` | `8080` | `golang:1.27.2-bookworm` | REST API & embedded workers (`/health`, `/ready`) |
| `postgres` | `iconfigly-postgres` | `5432` | `postgres:18-alpine` | Primary DB with native `uuidv7()` |
| `openbao` | `iconfigly-openbao` | `8200` | `openbao/openbao:2.1.0` | KV v2 & dynamic PostgreSQL secret engine |
| `openbao-init` | `iconfigly-openbao-init` | (none) | `openbao/openbao:2.1.0` | One-shot bootstrap script (`openbao/bootstrap.sh`) |
| `mailpit` | `iconfigly-mailpit` | `8025`, `1025` | `axllent/mailpit:v1.22` | Local SMTP server & web inbox |

### On-Demand Tool Profiles (`--profile tools`)

| Service | Container | Runtime | Purpose |
| :--- | :--- | :--- | :--- |
| `migrate` | `iconfigly-migrate` | `migrate/migrate:latest` | Applies SQL migrations from `../iconfigly-api/migrations` |
| `cli-dev` | `iconfigly-cli-dev` | `golang:1.27.2-bookworm` | Runs `go test ./...` inside `../iconfigly-cli` |
| `sdk-test` | `iconfigly-sdk-test` | `tools/sdk-test.Dockerfile` | Runs Go 1.27.2, Node.js 26, and Maven/Temurin tests across all 3 SDKs |

---

## CLI & SDK Test Targets

`cli-dev` and `sdk-test` build and test these companion repositories inside containers:

- **[`iconfigly-cli`](https://github.com/PathumSandeepa/iconfigly-cli)**: Terminal tool (`iconfigly` / `icfg`) that runs local commands with configs and OpenBao secrets injected strictly in memory (zero `.env` files on disk), diffs environments, inspects service context, and launches `psql` with ephemeral database credentials.
- **[`iconfigly-sdk-js`](https://github.com/PathumSandeepa/iconfigly-sdk-js)**: Zero-dependency Node.js and TypeScript SDK (`@iconfigly/sdk`) with typed synchronous getters, conditional `ETag` polling, private `#bundle` storage, update/rotation/drift events, and clean shutdown deregistration.
- **[`iconfigly-sdk-go`](https://github.com/PathumSandeepa/iconfigly-sdk-go)**: Zero-dependency Go SDK storing the active bundle in an `atomic.Pointer` for lock-free concurrent reads, polling with `If-None-Match` ETags, sending jittered heartbeats, and deregistering on `Close(ctx)`.
- **[`iconfigly-sdk-ja`](https://github.com/PathumSandeepa/iconfigly-sdk-ja)**: Two-module Maven SDK with a pure Java 21 client (`iconfigly-client`) and a Spring Boot 3.4 starter (`iconfigly-spring-boot-starter`) that loads config before bean initialization and normalizes keys for `@Value` and `@ConfigurationProperties`.

---

## Quick Start

Clone sibling `iconfigly-*` repositories into the same parent folder, then run from `iconfigly-infra`:

```bash
# 1. Copy environment defaults
cp .env.example .env

# 2. Boot the entire stack (waits for PostgreSQL, OpenBao, and openbao-init)
docker compose up -d

# 3. Run SQL migrations (000001 through 000019)
docker compose --profile tools run --rm migrate

# 4. Verify API + PostgreSQL + OpenBao readiness
curl -s http://localhost:8080/ready
```

---

## Common Commands

```bash
# Inspect running services and healthchecks
docker compose ps

# Follow logs for a single service
docker logs -f iconfigly-api

# Run database migrations
docker compose --profile tools run --rm migrate

# Execute CLI tests in container
docker compose --profile tools run --rm cli-dev

# Execute Go, Node.js/TS, and Java SDK test suites in container
docker compose --profile tools run --rm sdk-test

# Stop stack (keep volumes)
docker compose down

# Full reset including volumes (wipes local DB)
docker compose down -v
```

---

## OpenBao Auto-Bootstrap

On every startup, `openbao-init` executes [`openbao/bootstrap.sh`](./openbao/bootstrap.sh) idempotently:

- Enables **KV v2** at `secret/` and seeds `dev/payments-db`, `uat/payments-db`, `prod/payments-db`, and `uat/payment-cache` (preserving existing secret versions on restarts).
- Enables **Database Dynamic Secrets** at `database/`, binds to PostgreSQL, and creates `payments-db-readonly` and `payments-db-readwrite` roles (`1h` default TTL, `24h` max TTL).

---

## Environment Variables

Defined in [`.env.example`](./.env.example):

| Variable | Default | Description |
| :--- | :--- | :--- |
| `POSTGRES_DB` | `iconfigly` | PostgreSQL database name |
| `POSTGRES_USER` | `iconfigly` | PostgreSQL user |
| `POSTGRES_PASSWORD` | `change-me` | PostgreSQL password |
| `ICONFIGLY_VERSION` | `4.0.0` | Shared version injected into API, Web, and Docs |
| `ICONFIGLY_SMTP_HOST` | `mailpit` | SMTP host for notifications |
| `ICONFIGLY_SMTP_PORT` | `1025` | SMTP port |
| `ICONFIGLY_SMTP_FROM` | `noreply@iconfigly.local` | Notification sender address |
| `ICONFIGLY_RUN_EMBEDDED_WORKER` | `true` | Enable embedded outbox, expiry, and drift workers |
| `ICONFIGLY_WORKER_POLL_MS` | `2000` | Background worker polling interval (ms) |
| `OPENBAO_DEV_TOKEN` | `iconfigly-dev-root-token` | Dev root token for OpenBao & bootstrap |
| `ICONFIGLY_OPENBAO_ADDR` | `http://openbao:8200` | Internal OpenBao address |
| `ICONFIGLY_OPENBAO_TOKEN` | `iconfigly-dev-root-token` | API token for OpenBao calls |
| `ICONFIGLY_API_URL` | `http://api:8080` | Internal API URL passed into `cli-dev` & `sdk-test` |

---

## Centralized Releases

Tagging `iconfigly-infra` with `v*` triggers [`.github/workflows/release.yml`](./.github/workflows/release.yml), which creates the GitHub Release and propagates the tag to `iconfigly-api`, `iconfigly-web`, and `iconfigly-docs` using the `CROSS_REPO_PAT` secret.

```powershell
# Windows PowerShell
./scripts/release.ps1 -Version v4.0.2
```

```bash
# macOS / Linux
./scripts/release.sh v4.0.2
```

---

## Repository Structure

```text
.env.example                  # Environment template
.gitattributes                # Enforces LF line endings for container scripts
compose.yaml                  # Core services + tools profile
openbao/bootstrap.sh          # Idempotent OpenBao KV v2 & DB engine bootstrap
scripts/
├── release.ps1               # PowerShell release tag helper
└── release.sh                # Bash release tag helper
tools/sdk-test.Dockerfile     # Combined Go 1.27.2, Node 26 & Maven/Temurin image
.github/workflows/release.yml # Central cross-repo tag propagation workflow
```

---

## Ecosystem

| Repository | Role |
| :--- | :--- |
| [**iconfigly-infra**](https://github.com/PathumSandeepa/iconfigly-infra) | Docker Compose stack, OpenBao bootstrap & release orchestration (this repo) |
| [iconfigly-api](https://github.com/PathumSandeepa/iconfigly-api) | Go 1.27 modular monolith control-plane API |
| [iconfigly-web](https://github.com/PathumSandeepa/iconfigly-web) | Next.js 16 web console |
| [iconfigly-docs](https://github.com/PathumSandeepa/iconfigly-docs) | Marketing site, docs & engineering blueprints |
| [iconfigly-cli](https://github.com/PathumSandeepa/iconfigly-cli) | Cross-platform Go CLI (`iconfigly run` zero-disk injection) |
| [iconfigly-sdk-js](https://github.com/PathumSandeepa/iconfigly-sdk-js) | Zero-dependency Node.js / TypeScript SDK (`@iconfigly/sdk`) |
| [iconfigly-sdk-go](https://github.com/PathumSandeepa/iconfigly-sdk-go) | Zero-dependency Go SDK (`atomic.Pointer` snapshots) |
| [iconfigly-sdk-ja](https://github.com/PathumSandeepa/iconfigly-sdk-ja) | Java 21 client & Spring Boot 3.4 Starter SDK |
| [iconfigly-operator](https://github.com/PathumSandeepa/iconfigly-operator) | Kubernetes Operator for `ServiceConfigBinding` CRDs |

---

## License

MIT License.
