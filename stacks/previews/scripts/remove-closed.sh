#!/usr/bin/env bash
set -euo pipefail

# Usage: remove-closed.sh [--dry-run]
# Removes previews whose GitHub PR is closed or merged. Catches previews the
# remove workflow missed (PRs closed with merge conflicts, failed runs).
# Only removes on an explicit "closed" from the API: any error keeps the preview.
# Private repos need a token in $TOKEN_FILE (fine-grained, read-only pull requests).

ROOT=/opt/stacks/previews
TOKEN_FILE="$HOME/.config/previews/github-token"
DRY_RUN=false
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true

declare -A REPOS=(
  [onelist]=VictorWinberg/OneList
  [onemenu]=AnnieLeonia/oneMenu
  [oneweek]=VictorWinberg/OneWeek
  [qr-hunt]=VictorWinberg/qr-hunt
  [slopify]=VictorWinberg/slopify
)

AUTH=()
[[ -r "$TOKEN_FILE" ]] && AUTH=(-H "Authorization: Bearer $(<"$TOKEN_FILE")")

shopt -s nullglob
for dir in "$ROOT"/prs/*-pr-*/; do
  name=$(basename "$dir")
  app=${name%-pr-*}
  pr=${name##*-pr-}
  repo=${REPOS[$app]:-}

  if [[ -z "$repo" || ! "$pr" =~ ^[0-9]+$ ]]; then
    echo "$(date -Is) skip $name: unknown app or PR number"
    continue
  fi

  if ! state=$(curl -fsS --max-time 15 "${AUTH[@]}" \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/repos/$repo/pulls/$pr" | jq -er .state); then
    echo "$(date -Is) skip $name: could not read $repo#$pr"
    continue
  fi

  if [[ "$state" != "closed" ]]; then
    echo "$(date -Is) keep $name: $repo#$pr is $state"
    continue
  fi

  if $DRY_RUN; then
    echo "$(date -Is) would remove $name: $repo#$pr is closed"
  else
    echo "$(date -Is) remove $name: $repo#$pr is closed"
    "$ROOT/scripts/remove.sh" "$app" "$pr"
  fi
done
