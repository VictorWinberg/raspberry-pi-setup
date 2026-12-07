#!/usr/bin/env bash
set -euo pipefail

# Generates Traefik first-letter shortcuts from cities.txt:
#   https://z.codies.se/* -> 301 https://zagreb.codies.se/
# One HostRegexp router for all single-letter hosts, chained through one
# redirect per city (each only matches its own letter).
# Do not swap the rule for Host(`*.codies.se`): it would also catch unknown
# subdomains and request a wildcard certificate, which the HTTP challenge
# cannot issue.
# Note: Traefik cannot derive certificate names from HostRegexp. The certs for
# the letter hosts live in acme.json and are renewed from there; if acme.json
# is lost, add temporary Host(`<letter>.codies.se`) routers to reissue them.
# Usage: generate-traefik-shortcuts.sh

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CITIES_FILE="$ROOT/cities.txt"
OUT="$ROOT/../traefik/dynamic/preview-shortcuts.yaml"

mkdir -p "$(dirname "$OUT")"
TMP="$(mktemp "$ROOT/.preview-shortcuts.XXXXXX")"
trap 'rm -f "$TMP"' EXIT

chain=""
{
  echo "http:"
  echo "  middlewares:"
  while read -r city; do
    [[ -n "$city" ]] || continue
    letter=${city:0:1}
    chain+="${chain:+,}preview-short-${letter}"
    echo "    preview-short-${letter}: {redirectRegex: {permanent: true, regex: \"^https?://${letter}\\\\.codies\\\\.se.*\", replacement: \"https://${city}.codies.se/\"}}"
  done < "$CITIES_FILE"

  echo "  routers:"
  echo "    preview-short:"
  echo "      rule: HostRegexp(\`^[a-z]\\.codies\\.se\$\`)"
  echo "      entryPoints: [websecure]"
  echo "      middlewares: [${chain}]"
  echo "      service: ping@internal"
  echo "      tls: {certResolver: letsencrypt}"
} > "$TMP"

# Write in one step so the file provider never loads a half-written file.
chmod 664 "$TMP"
mv "$TMP" "$OUT"
trap - EXIT

echo "Wrote $OUT"
