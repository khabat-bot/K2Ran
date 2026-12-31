#!/usr/bin/env bash
# Generates fresh Flutter platform scaffolding with the current Flutter SDK.
# The generated folders are gitignored; CI runs this before building.
set -euo pipefail

cd "$(dirname "$0")/.."

platforms="${1:-android,ios}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

flutter create \
  --org bot.khabat \
  --project-name k2ran \
  --platforms "$platforms" \
  "$tmp/app" >/dev/null

for platform in ${platforms//,/ }; do
  rm -rf "./$platform"
  cp -R "$tmp/app/$platform" "./$platform"
done

echo "Scaffolded platforms: $platforms"
