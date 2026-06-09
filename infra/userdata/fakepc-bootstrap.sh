#!/bin/bash
# Boot do fake-PC (sala isolada): HTTP server (prova de isolamento) + agente de health em python
# que posta saúde assinada (HMAC) pro back. Sem internet/dependências externas — só stdlib.
exec > /var/log/fakepc.log 2>&1
set -x

# 1) HTTP server simulando o PC (a prova de isolamento: só o relay alcança)
echo "PC da sala 201 (.101) - aln-201-01" > /root/index.html
cd /root && nohup python3 -m http.server 80 >/var/log/fakepc-http.log 2>&1 &

# 2) agente de health (posta a cada 30s pro back; assina o corpo com HMAC-SHA256)
cat > /opt/healthcheck.py <<'PYEOF'
import json, hmac, hashlib, urllib.request, time, random, uuid, datetime, os
WEB = "${web_private_ip}"
SECRET = b"fiap-hc-dev-secret-troque-em-prod"
BASE = [
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-AAA111"},
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-BBB222"},
    {"tipo": "disco", "identificador": "SSD-256-SN-CCC333"},
    {"tipo": "gpu",   "identificador": "IGPU-INTEL-UHD"},
]
def comps():
    # se /tmp/furto.flag existir, "some" um pente de RAM -> dispara o alerta de furto
    c = list(BASE)
    if os.path.exists("/tmp/furto.flag"):
        c = [x for x in c if x["identificador"] != "RAM-8GB-SN-BBB222"]
    return c
def post():
    p = {
        "hostname": "ALN-201-01", "ip": "10.3.21.101", "mac": "02:00:0a:03:15:65",
        "ts": datetime.datetime.utcnow().isoformat() + "Z", "nonce": str(uuid.uuid4()),
        "online": True,
        "cpu_pct": round(random.uniform(5, 60), 1), "mem_pct": round(random.uniform(25, 70), 1),
        "disco_livre_gb": 175.0, "temp_cpu_c": round(random.uniform(38, 60), 1),
        "uptime_seg": 3600, "usuario_logado": "aluno", "componentes": comps(),
    }
    body = json.dumps(p, separators=(',', ':')).encode('utf-8')
    sig = hmac.new(SECRET, body, hashlib.sha256).hexdigest()
    req = urllib.request.Request(
        "http://%s/Health/Report" % WEB, data=body, method='POST',
        headers={'Content-Type': 'application/json; charset=utf-8', 'X-FIAP-Signature': 'sha256=' + sig})
    try:
        r = urllib.request.urlopen(req, timeout=15)
        print("OK", r.status, r.read().decode())
    except Exception as e:
        print("ERR", e)
while True:
    post()
    time.sleep(30)
PYEOF

nohup python3 /opt/healthcheck.py >/var/log/healthcheck.log 2>&1 &
