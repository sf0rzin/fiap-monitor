#!/usr/bin/env python3
"""
relay.py — Servidor-relay (pull-only), contraparte do relay-sim.ps1, para a EC2 Linux
que alcança as salas isoladas. O monitor NUNCA fala com o relay; o relay só fala com o
back, autenticado por segredo compartilhado (mTLS em produção).

Loop: puxa a fila do back (GET /Relay/Fila), executa cada comando e confirma (POST /Relay/Ack).
Para o fake-PC da sala (que roda um agente de health), o relay controla a energia DE VERDADE
via SSH: 'shutdown' mata o agente (para de reportar -> dashboard offline); 'wol' reinicia.
Assim o estado de energia "cola" mesmo com o agente postando a cada 30s.

Env: WEB_IP (host do back), FIAP_RELAY_SECRET, SALA_PC, SSH_KEY, POLL_S.
"""
import json, urllib.request, time, subprocess, os

BASE = "http://" + os.environ.get("WEB_IP", "localhost")
SECRET = os.environ.get("FIAP_RELAY_SECRET", "fiap-relay-dev-secret")
SALA_PC = os.environ.get("SALA_PC", "10.3.21.101")
KEY = os.environ.get("SSH_KEY", "/root/key.pem")
POLL_S = int(os.environ.get("POLL_S", "5"))


def ssh(remote_cmd):
    try:
        subprocess.run(
            ["ssh", "-i", KEY, "-o", "StrictHostKeyChecking=no", "-o", "ConnectTimeout=8",
             "ec2-user@" + SALA_PC, remote_cmd], timeout=25)
    except Exception as e:
        print("ssh err:", e, flush=True)


def http(path, data=None):
    headers = {"X-Relay-Secret": SECRET}
    body = None
    if data is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(data).encode("utf-8")
    req = urllib.request.Request(BASE + path, data=body, headers=headers,
                                 method=("POST" if data is not None else "GET"))
    return urllib.request.urlopen(req, timeout=15).read().decode()


def executar(tipo, ip):
    # Só o fake-PC .101 é uma máquina real (agente). Os outros refletem só via ACK.
    if ip != SALA_PC:
        return
    if tipo == "shutdown":
        ssh("sudo pkill -f healthcheck.py 2>/dev/null; true")
    elif tipo in ("wol", "reboot"):
        ssh("sudo bash -c 'pkill -f healthcheck.py 2>/dev/null; sleep 1; "
            "nohup python3 /opt/healthcheck.py >/var/log/healthcheck.log 2>&1 &'")


def loop():
    print("relay-aws iniciado; back=%s sala=%s" % (BASE, SALA_PC), flush=True)
    while True:
        try:
            raw = http("/Relay/Fila")
            cmds = json.loads(raw) if raw.strip() else []
            if isinstance(cmds, dict):
                cmds = [cmds]
            for c in cmds:
                tipo, ip, cid = c.get("Tipo"), c.get("Ip"), c.get("Id")
                print("exec '%s' em %s (id=%s)" % (tipo, ip, cid), flush=True)
                executar(tipo, ip)
                http("/Relay/Ack", {"id": cid, "status": "executado",
                                    "resultado": {"via": "relay-aws", "ip": ip}})
        except Exception as e:
            print("loop err:", e, flush=True)
        time.sleep(POLL_S)


if __name__ == "__main__":
    loop()
