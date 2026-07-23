#!/usr/bin/env python3
"""
Health agent for the isolated Linux demo PC.

It reports health every 30 seconds and signs each request body with HMAC-SHA256.
The script uses only the standard library, so it works without internet access.
Production inventory would come from the operating system. In this demo, creating
/tmp/theft.flag removes one RAM module from the fixed inventory and triggers an alert.

Environment: WEB_IP and FIAP_HC_SECRET.
"""
import json, hmac, hashlib, urllib.request, time, random, uuid, datetime, os

WEB = os.environ.get("WEB_IP", "localhost")
SECRET = os.environ.get("FIAP_HC_SECRET", "fiap-hc-dev-secret-replace-in-production").encode("utf-8")
INTERVALO_S = int(os.environ.get("INTERVALO_S", "30"))

BASE = [
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-AAA111"},
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-BBB222"},
    {"tipo": "disco", "identificador": "SSD-256-SN-CCC333"},
    {"tipo": "gpu",   "identificador": "IGPU-INTEL-UHD"},
]


def componentes():
    c = list(BASE)
    if os.path.exists("/tmp/theft.flag"):
        c = [x for x in c if x["identificador"] != "RAM-8GB-SN-BBB222"]
    return c


def montar_payload():
    return {
        "hostname": "ALN-201-01", "ip": "10.3.21.101", "mac": "02:00:0a:03:15:65",
        "ts": datetime.datetime.utcnow().isoformat() + "Z", "nonce": str(uuid.uuid4()),
        "online": True,
        "cpu_pct": round(random.uniform(5, 60), 1), "mem_pct": round(random.uniform(25, 70), 1),
        "disco_livre_gb": 175.0, "temp_cpu_c": round(random.uniform(38, 60), 1),
        "uptime_seg": 3600, "usuario_logado": "aluno", "componentes": componentes(),
    }


def postar():
    body = json.dumps(montar_payload(), separators=(",", ":")).encode("utf-8")
    sig = hmac.new(SECRET, body, hashlib.sha256).hexdigest()
    req = urllib.request.Request(
        "http://%s/Health/Report" % WEB, data=body, method="POST",
        headers={"Content-Type": "application/json; charset=utf-8", "X-FIAP-Signature": "sha256=" + sig})
    try:
        r = urllib.request.urlopen(req, timeout=15)
        print("OK", r.status, r.read().decode())
    except Exception as e:
        print("ERR", e)


if __name__ == "__main__":
    while True:
        postar()
        time.sleep(INTERVALO_S)
