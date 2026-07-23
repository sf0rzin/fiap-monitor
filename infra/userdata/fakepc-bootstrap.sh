#!/bin/bash
# Bootstrap the isolated demo PC with an HTTP probe and an HMAC-signed Python health agent.
# The implementation uses only the standard library and requires no internet access.
exec > /var/log/fakepc.log 2>&1
set -x

# 1) Start an HTTP probe reachable only by the relay.
echo "Lab 201 PC (.101) - student-201-01" > /root/index.html
cd /root && nohup python3 -m http.server 80 >/var/log/fakepc-http.log 2>&1 &

# 2) Start a health agent that reports to the backend every 30 seconds.
cat > /opt/healthcheck.py <<'PYEOF'
import json, hmac, hashlib, urllib.request, time, random, uuid, datetime, os
WEB = "${web_private_ip}"
SECRET = b"fiap-hc-dev-secret-replace-in-production"
BASE = [
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-AAA111"},
    {"tipo": "ram",   "identificador": "RAM-8GB-SN-BBB222"},
    {"tipo": "disco", "identificador": "SSD-256-SN-CCC333"},
    {"tipo": "gpu",   "identificador": "IGPU-INTEL-UHD"},
]
def comps():
    # Creating /tmp/theft.flag removes one RAM module and triggers the theft alert.
    c = list(BASE)
    if os.path.exists("/tmp/theft.flag"):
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
