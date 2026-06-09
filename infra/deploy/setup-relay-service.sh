#!/bin/bash
# Instala o relay como serviço systemd na EC2 Linux (sobrevive a reboot + auto-restart).
# Requer: /opt/relay.py já presente, /root/key.pem (chave SSH p/ a sala), env WEB_IP.
set -x

# encerra qualquer relay solto iniciado via nohup/setsid
pkill -f /opt/relay.py 2>/dev/null || true
sleep 1

cat > /etc/systemd/system/monitoria-relay.service <<EOF
[Unit]
Description=Monitoria servidor-relay (pull-only)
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
