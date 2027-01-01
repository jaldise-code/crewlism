#!/usr/bin/env bash
# First-boot setup for a dedicated server (Ubuntu 24.04). Safe to run again.
set -euo pipefail
cd /opt/crewlism
set -a; . ./.env; set +a

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -yq docker.io docker-compose-v2 curl ufw unattended-upgrades
systemctl enable --now docker

ufw default deny incoming
ufw default allow outgoing
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

if [ -n "${RUNTIME_IMAGE:-}" ]; then
  docker compose pull -q
  docker compose up -d
fi

cat > /etc/cron.d/crewlism <<'CRON'
* * * * * root /opt/crewlism/heartbeat.sh >/dev/null 2>&1
17 2 * * * root /opt/crewlism/backup.sh >>/var/log/crewlism-backup.log 2>&1
CRON
chmod 0644 /etc/cron.d/crewlism

/opt/crewlism/heartbeat.sh || true
