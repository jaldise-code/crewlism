#!/usr/bin/env bash
# Nightly copy of the runtime volume, kept for 7 days on this server. Off-server copies are the provider's snapshots.
set -euo pipefail
cd /opt/crewlism
source=/var/lib/docker/volumes/crewlism_runtime_data/_data
[ -d "$source" ] || exit 0

mkdir -p backups && chmod 700 backups
file="backups/runtime-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
tar -czf "$file.partial" -C "$source" .
tar -tzf "$file.partial" >/dev/null
mv "$file.partial" "$file"
date -u +%Y-%m-%dT%H:%M:%SZ > last_backup
find backups -name 'runtime-*.tar.gz' -mtime +7 -delete
