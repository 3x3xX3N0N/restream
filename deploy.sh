#!/usr/bin/env bash
# Usage: ./deploy.sh <box-ip>   — push this repo + .env to the box and install.
set -euo pipefail
IP=${1:?usage: ./deploy.sh <box-ip>}
cd "$(dirname "$0")"
[ -f .env ] || { echo "missing .env"; exit 1; }
ssh -o StrictHostKeyChecking=accept-new root@"$IP" 'mkdir -p /opt/restream'
scp -q install.sh .env root@"$IP":/opt/restream/
ssh root@"$IP" 'chmod 600 /opt/restream/.env && bash /opt/restream/install.sh'
