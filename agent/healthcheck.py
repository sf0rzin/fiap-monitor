#!/usr/bin/env python3
"""
healthcheck.py — Agente de health para PC Linux (contraparte do healthcheck.ps1).

Usado no fake-PC da sala isolada na AWS: posta saúde a cada 30s pro back, assinando
o corpo com HMAC-SHA256 (peso principal da validação). Só stdlib — roda sem internet.

Em produção a identidade/inventário viriam do SO (lscpu, free, lsblk, dmidecode...).
Aqui o inventário é fixo (fake-PC); se /tmp/furto.flag existir, "some" um pente de RAM
e o back dispara o alerta de furto (gatilho determinístico para a demo).

Env: WEB_IP (host do back, ex. 10.0.1.x), FIAP_HC_SECRET (segredo do HMAC).
"""
import json, hmac, hashlib, urllib.request, time, random, uuid, datetime, os

WEB = os.environ.get("WEB_IP", "localhost")
SECRET = os.environ.get("FIAP_HC_SECRET", "fiap-hc-dev-secret-troque-em-prod").encode("utf-8")
INTERVALO_S = int(os.environ.get("INTERVALO_S", "30"))

BASE = [
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-AAA111"},
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-BBB222"},
    {"tipo": "disco", "identificador": "SSD-256-SN-CCC333"},
    {"tipo": "gpu",   "identificador": "IGPU-INTEL-UHD"},
]


def componentes():
    c = list(BASE)
    if os.path.exists("/tmp/furto.flag"):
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
