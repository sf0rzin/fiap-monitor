#!/bin/bash
# Install the relay as a systemd service with boot persistence and automatic restart.
# Requires /opt/relay.py, /root/key.pem for lab SSH, and the WEB_IP environment variable.
set -x

# Stop any detached relay process previously started through nohup or setsid.
pkill -f /opt/relay.py 2>/dev/null || true
sleep 1

cat > /etc/systemd/system/monitoria-relay.service <<EOF
[Unit]
Description=FIAP Monitor pull-only relay server
After=network-online.target

[Service]
Environment=WEB_IP=$WEB_IP
Environment=SSH_KEY=/root/key.pem
Environment=SALA_PC=10.3.21.101
ExecStart=/usr/bin/python3 /opt/relay.py
Restart=always
RestartSec=3
User=root

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now monitoria-relay
sleep 3
echo "--- status ---"
systemctl is-active monitoria-relay
echo "--- log ---"
journalctl -u monitoria-relay --no-pager -n 6
