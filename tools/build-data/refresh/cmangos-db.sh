#!/usr/bin/env bash
# Data refresh (docs/03-DATA.md §9, ADR-056): installs a CMaNGOS classic-db checkout's world content into a MariaDB or
# MySQL database the way its InstallFullDB.sh does the content part (apply_content_db): Full_DB, then every
# Updates/[0-9]*.sql, then every Updates/Instances/[0-9]*.sql, in name order. Core updates, DBC data and ACID are left
# out: the builders only read content tables (loot, creatures, game objects, items, trainers).
#
#   tools/build-data/refresh/cmangos-db.sh <classic-db checkout> [database, default classicmangos]
#
# The mysql client must be on the PATH and log in by itself (~/.my.cnf or MYSQL_* variables). The database is dropped
# and made again.
set -euo pipefail

dir=${1:?usage: cmangos-db.sh <classic-db checkout> [database]}
db=${2:-classicmangos}

shopt -s nullglob
dumps=("$dir"/Full_DB/*.sql.gz)
if [ ${#dumps[@]} -ne 1 ]; then
  echo "expected one Full_DB/*.sql.gz in $dir, found ${#dumps[@]}" >&2
  exit 1
fi

mysql -e "DROP DATABASE IF EXISTS \`$db\`; CREATE DATABASE \`$db\` DEFAULT CHARACTER SET utf8mb4;"

echo "Full_DB: $(basename "${dumps[0]}")"
gzip -dc "${dumps[0]}" | mysql "$db"

count=0
for f in "$dir"/Updates/[0-9]*.sql; do
  mysql "$db" < "$f"
  count=$((count + 1))
done
echo "Updates: $count"

count=0
for f in "$dir"/Updates/Instances/[0-9]*.sql; do
  mysql "$db" < "$f"
  count=$((count + 1))
done
echo "Instance updates: $count"

mysql "$db" --batch --skip-column-names -e "SELECT COUNT(*) FROM creature_template" | sed 's/^/creature_template rows: /'
