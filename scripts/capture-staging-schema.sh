#!/usr/bin/env bash
# Read-only native schema capture. Run on an authorized private workstation.
# No data dump, production connection, remote SQL writes, or automatic restore.
set -euo pipefail
umask 077
die(){ printf '%s\n' "$*" >&2; exit 1; }
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
[[ $# -eq 1 ]] || die "Usage: bash scripts/capture-staging-schema.sh PRIVATE_EXISTING_DIRECTORY"
case "${PGHOST:-}" in
 db.qvnldjidqyuwglksdtlm.supabase.co)
  [[ "${PGUSER:-}" == postgres ]] || die "Wrong direct staging username" ;;
 aws-0-us-east-2.pooler.supabase.com)
  [[ "${PGUSER:-}" == postgres.qvnldjidqyuwglksdtlm ]] || die "Wrong session pooler staging username" ;;
 *) die "Refusing non-staging or implicit host" ;;
esac
[[ "${PGDATABASE:-}" == postgres && "${PGPORT:-5432}" == 5432 ]] || die "Unexpected database or port"
[[ -z "${PGHOSTADDR:-}" && -z "${PGSERVICE:-}" && -z "${PGSERVICEFILE:-}" ]] || die "Connection overrides are not allowed"
[[ "${PGSSLMODE:-}" == verify-full ]] || die "Require PGSSLMODE=verify-full with trusted CA"
[[ -d "$1" ]] || die "Output parent must already exist"
parent="$(cd -- "$1" && pwd -P)"
[[ "$parent" != "$root" && "$parent/" != "$root/"* ]] || die "Never export schema into the Git checkout"
for bin in pg_dump pg_restore psql sha256sum cmp; do command -v "$bin" >/dev/null || die "Missing $bin"; done
[[ "$(pg_dump --version)" =~ PostgreSQL\)\ 17\. ]] || die "Review and install PostgreSQL 17 client"
export PGOPTIONS="-c default_transaction_read_only=on -c statement_timeout=300000"
export PGCONNECT_TIMEOUT=15
out="$(mktemp -d "$parent/nipd-staging-schema.XXXXXXXX")"
capture(){ psql -X -w -q --csv -v ON_ERROR_STOP=1 -f "$root/sql/release_schema_fingerprint.sql" > "$1"; }
capture "$out/before.csv"
pg_dump -w --schema-only --schema=public --schema=wf_secure --format=custom --no-comments --file="$out/schema.dump"
pg_restore --list "$out/schema.dump" > "$out/restore-toc.txt"
# Keep ownership, ACL and default privileges; review them before rehearsal.
pg_restore --file="$out/schema-review.sql" "$out/schema.dump"
if grep -Eq '^[0-9]+; [0-9]+ [0-9]+ (TABLE DATA|SEQUENCE SET|MATERIALIZED VIEW DATA|BLOB DATA|BLOBS) ' "$out/restore-toc.txt"; then
 die "Unexpected data object. Quarantine output; do not use it."
fi
capture "$out/after.csv"
cmp -s "$out/before.csv" "$out/after.csv" || die "Schema drift during capture. Quarantine output and recapture after freeze."
(cd "$out" && sha256sum schema.dump schema-review.sql restore-toc.txt before.csv after.csv > SHA256SUMS)
printf 'Private staging schema candidate: %s\n' "$out"
printf '%s\n' "Review embedded literals, managed-schema dependencies, owners/grants, extensions, and legacy objects. NOT authorized for production restore."
