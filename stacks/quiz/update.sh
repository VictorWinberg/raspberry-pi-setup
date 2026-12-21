#!/bin/sh
# Updates the quiz to the newest image from GitHub: pull, restart, wait until healthy.
# Run it after a merge to main, once the "Build and push image" workflow is green:
#   /opt/stacks/quiz/update.sh
set -eu
cd "$(dirname "$0")"

before=$(docker inspect --format "{{.Image}}" quiz 2>/dev/null || true)
docker compose pull
docker compose up -d --remove-orphans

# Right after a restart some requests fail for up to half a minute, so wait for the health check.
i=0
until [ "$(docker inspect --format "{{.State.Health.Status}}" quiz)" = healthy ]; do
  i=$((i + 1))
  if [ "$i" -gt 36 ]; then
    echo "quiz is not healthy after 3 minutes:" >&2
    docker compose logs --tail 30 >&2
    exit 1
  fi
  sleep 5
done

after=$(docker inspect --format "{{.Image}}" quiz)
if [ "$before" = "$after" ]; then echo "Already up to date."; else echo "Updated and healthy."; fi
docker image prune -f >/dev/null
