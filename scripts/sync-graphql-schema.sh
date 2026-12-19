#!/bin/bash
# Copies the GraphQL schema from the backend repository into query/schema.graphqls.
# The production backend does not serve introspection, so the schema source of truth
# is hyuabot-backend-kotlin/src/main/resources/schema/schema.graphqls.
#
# Usage:
#   scripts/sync-graphql-schema.sh                 # download from the backend main branch
#   scripts/sync-graphql-schema.sh <path-to-file>  # copy from a local backend checkout
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
target="$repo_root/query/schema.graphqls"
source_url="https://raw.githubusercontent.com/hyuabot-developers/hyuabot-backend-kotlin/main/src/main/resources/schema/schema.graphqls"

if [ "$#" -ge 1 ]; then
  cp "$1" "$target"
else
  temporary="$(mktemp)"
  trap 'rm -f "$temporary"' EXIT
  curl --fail --silent --show-error --location "$source_url" -o "$temporary"
  mv "$temporary" "$target"
fi

echo "Updated $target"
