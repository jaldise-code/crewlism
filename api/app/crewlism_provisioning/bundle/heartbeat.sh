#!/usr/bin/env bash
# Tells the control plane whether this server is healthy. Runs every minute from cron.
set -uo pipefail
cd /opt/crewlism
set -a; . ./.env; set +a

docker=false runtime=false ok=false version="base"
docker info >/dev/null 2>&1 && docker=true
if [ -n "${RUNTIME_IMAGE:-}" ]; then
  version="${RUNTIME_IMAGE##*[:/]}"
  [ -n "$(docker compose ps -q --status running runtime 2>/dev/null)" ] && runtime=true
  [ "$docker" = true ] && [ "$runtime" = true ] && ok=true
  services="{\"docker\":$docker,\"runtime\":$runtime}"
else
  ok=$docker
  services="{\"docker\":$docker}"
fi

disk=$(df --output=pcent / | tail -1 | tr -dc '0-9')
backup=null
[ -f last_backup ] && backup="\"$(cat last_backup)\""

# The token goes through stdin so it never shows up in the process list.
printf 'header = "Authorization: Bearer %s"\n' "$RUNTIME_TOKEN" | curl -fsS -m 20 --retry 2 -K - \
  -H 'Content-Type: application/json' \
  -d "{\"version\":\"${version:0:60}\",\"ok\":$ok,\"services\":$services,\"disk_used_pct\":${disk:-0},\"last_backup_at\":$backup}" \
  "$CONTROL_PLANE_URL/v1/runtime/heartbeat"
