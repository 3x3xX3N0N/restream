#!/usr/bin/env bash
# Turn a fresh Ubuntu 24.04 box into the BloomVerdantly multistream relay.
# Run as root on the box, from the repo dir, with a filled-in .env next to it.
set -euo pipefail
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
[ -f .env ] || { echo "missing .env (copy .env.example)"; exit 1; }
set -a; . ./.env; set +a
: "${RESTREAM_INGEST_KEY:?set RESTREAM_INGEST_KEY in .env}"

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -yq nginx libnginx-mod-rtmp ffmpeg ufw fail2ban
timedatectl set-timezone America/New_York || true

# SSH: keys only
cat > /etc/ssh/sshd_config.d/00-hardening.conf <<'EOF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
EOF
sshd -t && systemctl reload ssh

# Firewall: ssh + rtmp ingest only
ufw allow 22/tcp
ufw allow 1935/tcp
ufw --force enable
systemctl enable --now fail2ban

# Ingest auth: on_publish hits this; only the right stream key gets 200
cat > /etc/nginx/conf.d/rtmp-auth.conf <<EOF
server {
    listen 127.0.0.1:8081;
    location /auth {
        if (\$arg_name = "${RESTREAM_INGEST_KEY}") { return 200; }
        return 403;
    }
}
EOF
rm -f /etc/nginx/sites-enabled/default

# Targets: each only added if its key is set
mkdir -p /etc/nginx/rtmp.d
{
  echo "rtmp {"
  echo "  server {"
  echo "    listen 1935;"
  echo "    chunk_size 4096;"
  echo "    application live {"
  echo "      live on;"
  echo "      record off;"
  echo "      allow play 127.0.0.1;"
  echo "      deny play all;"
  echo "      on_publish http://127.0.0.1:8081/auth;"
  [ -n "${TWITCH_STREAM_KEY:-}" ] && echo "      push ${TWITCH_RTMP_URL:-rtmp://live.twitch.tv/app}/${TWITCH_STREAM_KEY};"
  [ -n "${RUMBLE_STREAM_KEY:-}" ] && echo "      push ${RUMBLE_RTMP_URL%/}/${RUMBLE_STREAM_KEY};"
  # Kick is rtmps only; nginx-rtmp can't push TLS, so ffmpeg copies it (no re-encode)
  [ -n "${KICK_STREAM_KEY:-}" ] && echo "      exec_push /usr/bin/ffmpeg -loglevel error -i rtmp://127.0.0.1/live/\$name -c copy -f flv ${KICK_RTMP_URL%/}/${KICK_STREAM_KEY};"
  echo "    }"
  echo "  }"
  echo "}"
} > /etc/nginx/rtmp.d/restream.conf
chmod 600 /etc/nginx/rtmp.d/restream.conf /etc/nginx/conf.d/rtmp-auth.conf

grep -q 'rtmp.d/' /etc/nginx/nginx.conf || echo 'include /etc/nginx/rtmp.d/*.conf;' >> /etc/nginx/nginx.conf

nginx -t
systemctl enable nginx
systemctl restart nginx

IP=$(curl -s4 ifconfig.me || hostname -I | awk '{print $1}')
echo
echo "Relay up. OBS: Server rtmp://${IP}/live   Stream key: (RESTREAM_INGEST_KEY)"
