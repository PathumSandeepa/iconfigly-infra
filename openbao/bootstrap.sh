#!/bin/sh
set -eu

echo "[openbao-init] Waiting for OpenBao at ${BAO_ADDR}..."
attempts=0
until bao status >/dev/null 2>&1; do
  attempts=$((attempts + 1))
  if [ "${attempts}" -ge 30 ]; then
    echo "[openbao-init] ERROR: OpenBao did not become ready within 30 seconds." >&2
    exit 1
  fi
  sleep 1
done

echo "[openbao-init] Ensuring KV v2 secrets engine is enabled at secret/..."
if ! bao secrets list | grep -q '^secret/'; then
  bao secrets enable -path=secret -version=2 kv >/dev/null
  echo "[openbao-init] Enabled KV v2 engine at secret/."
else
  echo "[openbao-init] KV v2 engine already enabled at secret/."
fi

seed_kv_secret() {
  secret_path="$1"
  shift
  if bao kv get "${secret_path}" >/dev/null 2>&1; then
    echo "[openbao-init] Seed secret already exists at ${secret_path}; preserving current version."
    return 0
  fi
  bao kv put "${secret_path}" "$@" >/dev/null
  echo "[openbao-init] Seeded initial secret at ${secret_path}."
}

seed_kv_secret "secret/uat/payments-db" \
  "password=uat-payments-db-initial-secret" \
  "username=payments_uat" \
  "host=postgres" \
  "port=5432" \
  "database=${POSTGRES_DB}"

seed_kv_secret "secret/prod/payments-db" \
  "password=prod-payments-db-initial-secret" \
  "username=payments_prod" \
  "host=postgres" \
  "port=5432" \
  "database=${POSTGRES_DB}"

seed_kv_secret "secret/uat/payment-cache" \
  "password=uat-payment-cache-initial-secret" \
  "host=redis" \
  "port=6379"

seed_kv_secret "secret/dev/payments-db" \
  "password=dev-payments-db-initial-secret" \
  "username=payments_dev" \
  "host=postgres" \
  "port=5432" \
  "database=${POSTGRES_DB}"

echo "[openbao-init] Ensuring Database Dynamic Secrets engine is enabled at database/..."
if ! bao secrets list | grep -q '^database/'; then
  bao secrets enable database >/dev/null
  echo "[openbao-init] Enabled database secrets engine at database/."
else
  echo "[openbao-init] Database secrets engine already enabled at database/."
fi

echo "[openbao-init] Configuring database/config/payments-db..."
bao write database/config/payments-db \
  plugin_name=postgresql-database-plugin \
  allowed_roles="payments-db-readonly,payments-db-readwrite" \
  connection_url="postgresql://{{username}}:{{password}}@postgres:5432/${POSTGRES_DB}?sslmode=disable" \
  username="${POSTGRES_USER}" \
  password="${POSTGRES_PASSWORD}" >/dev/null

echo "[openbao-init] Configuring database/roles/payments-db-readonly..."
bao write database/roles/payments-db-readonly \
  db_name=payments-db \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT pg_read_all_data TO \"{{name}}\";" \
  revocation_statements="SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename = '{{name}}'; REVOKE pg_read_all_data FROM \"{{name}}\"; REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM \"{{name}}\"; DROP ROLE IF EXISTS \"{{name}}\";" \
  default_ttl="1h" \
  max_ttl="24h" >/dev/null

echo "[openbao-init] Configuring database/roles/payments-db-readwrite..."
bao write database/roles/payments-db-readwrite \
  db_name=payments-db \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT USAGE ON SCHEMA public TO \"{{name}}\"; GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO \"{{name}}\"; GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO \"{{name}}\";" \
  revocation_statements="SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename = '{{name}}'; REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM \"{{name}}\"; REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM \"{{name}}\"; REVOKE USAGE ON SCHEMA public FROM \"{{name}}\"; DROP ROLE IF EXISTS \"{{name}}\";" \
  default_ttl="1h" \
  max_ttl="24h" >/dev/null

echo "[openbao-init] Bootstrap completed successfully."
