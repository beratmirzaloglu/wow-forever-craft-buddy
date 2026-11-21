#!/usr/bin/env bash
# Data refresh, step 2 (docs/03-DATA.md §9, ADR-056): runs every data pipeline in dependency order against the given
# upstream checkouts, then the offline tests. A step that fails is recorded and the rest still run (its old output
# stays); tools/out/refresh/status.tsv gets one line per step (name, ok|fail|skip, seconds) and
# tools/out/refresh/<step>.log its output. Exit code 1 when a step or the tests failed.
#
#   QUESTIEDB=<QuestieDB checkout, generated: lua5.1 generate.lua Forever>
#   CMANGOS=<classic-db checkout>  CMANGOS_SHA=<its commit>          (database: tools/build-data/refresh/cmangos-db.sh)
#   FOREVER_BUILD=<wowf build>  FOREVER_CHANGED=true|false             (false: the client tables are not dumped again)
#   LUA=lua5.1 (default)
#   tools/build-data/refresh/run.sh
#
# Run from the repository root.
set -uo pipefail

: "${QUESTIEDB:?QUESTIEDB is not set}"
: "${CMANGOS:?CMANGOS is not set}"
: "${CMANGOS_SHA:?CMANGOS_SHA is not set}"
: "${FOREVER_BUILD:?FOREVER_BUILD is not set}"
FOREVER_CHANGED=${FOREVER_CHANGED:-false}
LUA=${LUA:-lua5.1}

out=tools/out/refresh
mkdir -p "$out"
: > "$out/status.tsv"
failed=0

shopt -s nullglob
dumps=("$CMANGOS"/Full_DB/*.sql.gz)
dump=${dumps[0]:-}
zver=$(basename "${dump:-none}" | sed -n 's/.*_\(z[0-9]*\)\.sql\.gz$/\1/p')
cm="CMaNGOS classic-db ${CMANGOS_SHA:0:7}"

# step <name> <command...>
step() {
  local name=$1; shift
  local start=$SECONDS
  echo "::group::$name"
  "$@" > "$out/$name.log" 2>&1
  local code=$?
  tail -n 40 "$out/$name.log"
  echo "::endgroup::"
  if [ $code -eq 0 ]; then
    printf '%s\tok\t%d\n' "$name" $((SECONDS - start)) >> "$out/status.tsv"
  else
    failed=1
    echo "::error title=Data refresh::$name failed (exit $code)"
    printf '%s\tfail\t%d\n' "$name" $((SECONDS - start)) >> "$out/status.tsv"
  fi
}

skip() { printf '%s\tskip\t0\n' "$1" >> "$out/status.tsv"; }

# 1. The Forever client's tables (wago.tools), only for a new build.
if [ "$FOREVER_CHANGED" = true ]; then
  step forever-tables node tools/build-data/forever-tables.js --build "$FOREVER_BUILD"
  step forever-recipes node tools/build-data/forever-tables.js --build "$FOREVER_BUILD" --recipes
else
  skip forever-tables; skip forever-recipes
fi

# 2. CMaNGOS classic-db: fishing from the database, recipes from the dump.
step cmangos-fishing "$LUA" tools/build-data/build-cmangos-fishing.lua --source "$cm"
if [ -n "$dump" ]; then
  step cmangos-recipes node tools/build-data/cmangos-recipes.js --dump "$dump" --source "$cm${zver:+ ($zver)}"
  step cmangos-profession-items node tools/build-data/cmangos-profession-items.js --dump "$dump" --source "$cm${zver:+ ($zver)}"
else
  echo "::error title=Data refresh::no Full_DB dump in $CMANGOS"
  failed=1
  printf 'cmangos-recipes\tfail\t0\n' >> "$out/status.tsv"
fi

# 3. Everything the addon loads.
step fishing "$LUA" tools/build-data/build-fishing.lua --questiedb "$QUESTIEDB"
# what a fishing container holds on average: reads the fishing data just built
if [ -n "$dump" ]; then
  step cmangos-containers node tools/build-data/cmangos-containers.js --dump "$dump" --source "$cm${zver:+ ($zver)}"
fi
step travel "$LUA" tools/build-data/build-travel.lua
step recipes "$LUA" tools/build-data/build-recipes.lua
# where each recipe item is got: reads the recipes just built (ADR-090: Forever's recipe items, QuestieDB traces)
step recipe-sources "$LUA" tools/build-data/build-recipe-sources.lua --questie "$QUESTIEDB"

# 4. The offline tests on the new data.
step tests "$LUA" tests/run.lua

exit $failed
