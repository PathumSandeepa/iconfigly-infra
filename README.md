# iconfigly-infra

Local Docker Compose stack, OpenBao secret-engine bootstrap, database migrations, polyglot CLI/SDK tool runners, and centralized release orchestration for **iconfigly** — the self-hosted, open-source developer control plane.

---

## Overview

`iconfigly-infra` boots the entire iconfigly platform on your machine with a single command and zero cloud cost. All sibling repositories are bind-mounted into containers so you do not need Go, Node.js, Java, or Maven installed on the host.

| Service | Container | Port | Endpoint | Description |
| :--- | :--- | :--- | :--- | :--- |
| `web` | `iconfigly-web` | `3000` | http://localhost:3000 | Next.js control plane console |
| `docs` | `iconfigly-docs` | `3001` | http://localhost:3001 | Marketing site, docs & engineering blueprints |
| `api` | `iconfigly-api` | `8080` | http://localhost:8080 | Go 1.27 REST API & embedded worker (`/health`, `/ready`) |
| `postgres` | `iconfigly-postgres` | `5432` | `127.0.0.1:5432` | PostgreSQL 18 with native `uuidv7()` |
| `openbao` | `iconfigly-openbao` | `8200` | http://localhost:8200 | OpenBao 2.1.0 KV v2 & dynamic DB secrets engine |
| `openbao-init` | `iconfigly-openbao-init` | — | one-shot | Seeds KV v2 paths & PostgreSQL dynamic secret roles |
| `mailpit` | `iconfigly-mailpit` | `8025` / `1025` | http://localhost:8025 | Local SMTP catcher & web inbox |

All host ports bind strictly to `127.0.0.1`.

### Tools Profile Services

| Service | Container | Purpose |
| :--- | :--- | :--- |
| `migrate` | `iconfigly-migrate` | Runs `migrate/migrate` SQL migrations from `../iconfigly-api/migrations` |
| `cli-dev` | `iconfigly-cli-dev` | Runs Go 1.27.2 tests in `../iconfigly-cli` |
| `sdk-test` | `iconfigly-sdk-test` | Runs Go (`iconfigly-sdk-go`), Node.js 26 (`iconfigly-sdk-js`), and Maven/Java (`iconfigly-sdk-ja`) test suites |

---

## Repository Structure

```text
.env.example                 # Default environment variables (copy to .env)
.gitattributes               # Enforces LF endings for shell scripts
compose.yaml                 # Core stack + tools profile services
openbao/
└── bootstrap.sh             # One-shot OpenBao KV v2 & PostgreSQL role bootstrap
scripts/
├── release.ps1              # Windows PowerShell central release script
└── release.sh               # Bash central release script
tools/
└── sdk-test.Dockerfile      # Polyglot test image (Go 1.27.2, Node 26, Maven + JDK)
.github/workflows/
└── release.yml              # Central Release workflow propagating tags across repos
```

---

## Quick Start

Place the sibling `iconfigly-*` repositories side-by-side in the same parent directory, then run from `iconfigly-infra`:

```bash
# 1. Create your local environment file
cp .env.example .env

# 2. Boot the stack (PostgreSQL, OpenBao, openbao-init, Mailpit, API, Web, Docs)
docker compose up -d

# 3. Apply database migrations
docker compose --profile tools run --rm migrate

# 4. Verify API readiness (PostgreSQL + OpenBao)
curl -s http://localhost:8080/ready
```

---

## Running Tool Profiles

```bash
# Check container health
docker compose ps

# Run database migrations
docker compose --profile tools run --rm migrate

# Run iconfigly-cli tests inside Docker
docker compose --profile tools run --rm cli-dev

# Run Go, Node.js/TypeScript, and Java SDK test suites inside Docker
docker compose --profile tools run --rm sdk-test

# Tail API logs
docker logs -f iconfigly-api

# Stop the stack
docker compose down
```

---

## Environment Variables

| Variable | Default | Description |
| :--- | :--- | :--- |
| `POSTGRES_DB` | `iconfigly` | PostgreSQL database name |
| `POSTGRES_USER` | `iconfigly` | PostgreSQL superuser for local dev |
| `POSTGRES_PASSWORD` | `change-me` | PostgreSQL password |
| `ICONFIGLY_VERSION` | `4.0.0` | Platform version passed to API, Web, and Docs |
| `ICONFIGLY_SMTP_HOST` | `mailpit` | Outbound SMTP host |
| `ICONFIGLY_SMTP_PORT` | `1025` | Outbound SMTP port |
| `ICONFIGLY_SMTP_FROM` | `noreply@iconfigly.local` | Sender address for notifications |
| `ICONFIGLY_RUN_EMBEDDED_WORKER` | `true` | Runs background outbox, expiry, and drift workers in API |
| `ICONFIGLY_WORKER_POLL_MS` | `2000` | Worker polling interval in milliseconds |
| `OPENBAO_DEV_TOKEN` | `iconfigly-dev-root-token` | Dev root token for OpenBao and `openbao-init` |
| `ICONFIGLY_OPENBAO_ADDR` | `http://openbao:8200` | OpenBao server URL inside the Docker network |
| `ICONFIGLY_OPENBAO_TOKEN` | `iconfigly-dev-root-token` | Token used by `iconfigly-api` to call OpenBao |
| `ICONFIGLY_API_URL` | `http://api:8080` | API URL passed into `cli-dev` and `sdk-test` |

---

## OpenBao Bootstrap

`openbao-init` runs `openbao/bootstrap.sh` on startup and idempotently configures:

- **KV v2 engine** at `secret/` with initial seed entries for `dev/payments-db`, `uat/payments-db`, `prod/payments-db`, and `uat/payment-cache` (preserving existing versions if already present).
- **Database Dynamic Secrets engine** at `database/` connected to PostgreSQL with `payments-db-readonly` and `payments-db-readwrite` roles (`1h` default TTL, `24h` max TTL).

---

## Centralized Releases

Pushing a version tag (`v*`) to `iconfigly-infra` triggers `.github/workflows/release.yml`, which creates the GitHub Release and propagates the tag to `iconfigly-api`, `iconfigly-web`, and `iconfigly-docs` using the `CROSS_REPO_PAT` repository secret.

```powershell
# PowerShell
./scripts/release.ps1 -Version v4.0.0
```

```bash
# Bash
./scripts/release.sh v4.0.0
```

---

## Related Repositories

- [iconfigly-api](https://github.com/PathumSandeepa/iconfigly-api) — Go modular monolith control-plane API
- [iconfigly-web](https://github.com/PathumSandeepa/iconfigly-web) — Next.js control plane console
- [iconfigly-docs](https://github.com/PathumSandeepa/iconfigly-docs) — Marketing site, documentation & blueprints
- [iconfigly-cli](https://github.com/PathumSandeepa/iconfigly-cli) — Cross-platform Go CLI (`iconfigly` / `icfg`)
- [iconfigly-sdk-js](https://github.com/PathumSandeepa/iconfigly-sdk-js) — Zero-dependency Node.js / TypeScript SDK
- [iconfigly-sdk-go](https://github.com/PathumSandeepa/iconfigly-sdk-go) — Zero-dependency Go SDK
- [iconfigly-sdk-ja](https://github.com/PathumSandeepa/iconfigly-sdk-ja) — Java 21 & Spring Boot 3.4 Starter SDK
- [iconfigly-operator](https://github.com/PathumSandeepa/iconfigly-operator) — Kubernetes Operator (Phase 5)

---

## License

MIT License.
