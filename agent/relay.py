#!/usr/bin/env python3
"""
Pull-only relay server for the Linux EC2 instance that can reach isolated labs.
The monitor never contacts the relay directly. The relay only contacts the backend
and authenticates with a shared secret (mTLS in production).

The loop pulls commands from GET /Relay/Fila, executes them, and acknowledges them
through POST /Relay/Ack. For the demo PC, SSH controls the health agent process so
shutdown and wake commands are reflected by the dashboard.

Environment: WEB_IP, FIAP_RELAY_SECRET, SALA_PC, SSH_KEY, and POLL_S.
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
    # Only demo PC .101 runs an agent. Other machines are represented by acknowledgements.
    if ip != SALA_PC:
        return
    if tipo == "shutdown":
        ssh("sudo pkill -f healthcheck.py 2>/dev/null; true")
    elif tipo in ("wol", "reboot"):
        ssh("sudo bash -c 'pkill -f healthcheck.py 2>/dev/null; sleep 1; "
            "nohup python3 /opt/healthcheck.py >/var/log/healthcheck.log 2>&1 &'")


def loop():
    print("relay-aws started; backend=%s lab_pc=%s" % (BASE, SALA_PC), flush=True)
    while True:
        try:
            raw = http("/Relay/Fila")
            cmds = json.loads(raw) if raw.strip() else []
            if isinstance(cmds, dict):
                cmds = [cmds]
            for c in cmds:
                tipo, ip, cid = c.get("Tipo"), c.get("Ip"), c.get("Id")
                print("executing '%s' on %s (id=%s)" % (tipo, ip, cid), flush=True)
                executar(tipo, ip)
                http("/Relay/Ack", {"id": cid, "status": "executado",
                                    "resultado": {"via": "relay-aws", "ip": ip}})
        except Exception as e:
            print("loop err:", e, flush=True)
        time.sleep(POLL_S)


if __name__ == "__main__":
    loop()
