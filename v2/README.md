# Cyber Security 108931 (v2)

- Lesson 1A: Firewall and segmentation with pf on loopback.
- Lesson 1B: Verify a software release - checksums and digital signatures.
- Lesson 2A: Intrusion detection with Suricata on offline PCAPs.
- Lesson 2B: Decide whether an host should trust an HTTPS server (TLS/PKI).

## Classroom setup (both lessons)

Use Terminal. Pairs predict each result before it
runs; one pair explains; a rotating recorder writes observed results on the
board. Student devices optional. Sessions run offline after setup.

Before class check:

```sh
openssl version
shasum --version
curl --version
python3 -c 'import ssl; print(ssl.OPENSSL_VERSION)'
suricata --version
sudo pfctl -s info
```

To install suricata with homebrew: `brew install suricata jq`.

---

# Lesson 1 (120 min)

| Minutes | Part                                                                      |
| ------- | ------------------------------------------------------------------------- |
| 0-5     | Framing: who may talk to whom (A), and how do we know data is genuine (B) |
| 5-55    | Part A - pf firewall/segmentation                                         |
| 55-65   | Break                                                                     |
| 65-115  | Part B - checksum and signature verification                              |
| 115-120 | Exit ticket                                                               |

## Lesson 1A - Firewall and segmentation with pf (50 min)

Zones simulated by loopback aliases: external 127.0.0.2, DMZ/web 127.0.0.3,
internal/app 127.0.0.4, management/admin 127.0.0.5. Policy: allow only
ext -> web:8443, web -> app:8080, admin -> web/app:2222 (fake SSH); established
replies via state; all other inter-zone traffic denied.

Timeline:
- 5-15 zones/default-deny/stateful concepts, draw matrix
- 15-25 start listeners + baseline tests
- 25-40 build pf rules together ·
- 40-52 verification matrix + counters/states
- 52-55 cleanup + limits.

Listeners - save `lab1_servers.py`, run `python3 lab1_servers.py`:

```python
import socket, threading

SERVICES = [
    ("127.0.0.3", 8443, "web"),
    ("127.0.0.4", 8080, "app"),
    ("127.0.0.3", 2222, "web-admin"),
    ("127.0.0.4", 2222, "app-admin"),
]


def serve(ip, port, name):
    s = socket.socket()
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((ip, port))
    s.listen(5)
    print("listening", name, ip, port, flush=True)
    while True:
        c, a = s.accept()
        c.sendall(f"HTTP/1.1 200 OK\r\nContent-Length: {len(name)}\r\n\r\n{name}".encode())
        c.close()


for ip, port, name in SERVICES:
    threading.Thread(target=serve, args=(ip, port, name), daemon=True).start()

threading.Event().wait()
```

### Startup

Before check if loopback is properly configured fro these addresses:
```sh
sudo ifconfig lo0 alias 127.0.0.2
sudo ifconfig lo0 alias 127.0.0.3
sudo ifconfig lo0 alias 127.0.0.4
```

Theoretically, lo0 aliases persist until reboot; remove with `sudo ifconfig lo0 -alias 127.0.0.X`.

Baseline (predict first): everything reachable.
```sh
curl --noproxy '*' --interface 127.0.0.2 http://127.0.0.3:8443
nc -s 127.0.0.2 -z -w 2 127.0.0.4 8080; echo $?
nc -s 127.0.0.5 -z -w 2 127.0.0.4 2222; echo $?
```

Rules - save `lab1.pf`, load into a dedicated anchor:

```
ext   = "127.0.0.2"
web   = "127.0.0.3"
app   = "127.0.0.4"
admin = "127.0.0.5"
pass  quick on lo0 proto tcp from $ext   to $web port 8443 keep state
pass  quick on lo0 proto tcp from $web   to $app port 8080 keep state
pass  quick on lo0 proto tcp from $admin to { $web $app } port 2222 keep state
block drop quick on lo0 proto tcp from { $ext $web $app $admin } to { $web $app }
```

```sh
sudo pfctl -a lab1 -f lab1.pf
sudo pfctl -E                 # if pf was disabled; note the token
sudo pfctl -a lab1 -s rules -v
```
Teach: first-match `quick`, `keep state` admits replies, last rule =
default deny, loopback-only so Wi-Fi/LAN untouched.

### Verification matrix with

```sh
curl --noproxy '*' --interface SRC http://DST:PORT
```

or

```sh 
 nc -s SRC -z -w 2 DST PORT
```

to check:

- ext -> web:8443 allow
- ext -> web:2222 deny
- ext -> app:8080 deny
- web -> app:8080 allow
- web -> app:2222 deny 
- admin -> web:2222 allow
- admin -> app:2222 allow
- app -> web:8443 deny.

Then

```sh
sudo pfctl -a lab1 -s rules -v
```

for counters and 

```sh
sudo pfctl -s state | grep 127.0.0
```

for state table

### Optional

Opening ext -> app

### Cleanup

```sh
sudo pfctl -a lab1 -F all
sudo pfctl -X <token> # if pf was disabled before class
```

## Lesson 2B - Verify a software release (50 min)

Goal: what a trusted checksum establishes, and verifying an update with the
publisher's public key. Class plays publisher, mirror, verifier; verifier got
`publisher.pub` through a trusted channel. Dummy text files only.

Timeline: 65-72 roles/trust · 72-85 checksum + one-digit change ·
85-95 checksum from mirror vs publisher · 95-105 sign · 105-115 verify
three cases.

```sh
lab1_dir=$(mktemp -d); cd "$lab1_dir"
printf 'release=1.0\n' > release.txt
shasum -a 256 release.txt > publisher.sha256
shasum -a 256 -c publisher.sha256          # release.txt: OK
printf 'release=1.1\n' > changed.txt
shasum -a 256 release.txt changed.txt      # different digests

shasum -a 256 changed.txt > mirror.sha256
shasum -a 256 -c mirror.sha256             # OK - but who computed it?
cp release.txt original.txt; cp changed.txt release.txt
shasum -a 256 -c publisher.sha256          # FAILED
cp original.txt release.txt
```

> Key question: which reference digest should the verifier trust, and why does a checksum next to the file on the same mirror prove nothing about origin?

```sh
umask 077
openssl genrsa -out publisher.key 2048
openssl rsa -in publisher.key -pubout -out publisher.pub
openssl dgst -sha256 -sign publisher.key -out release.sig release.txt

openssl dgst -sha256 -verify publisher.pub -signature release.sig release.txt
openssl dgst -sha256 -verify publisher.pub -signature release.sig changed.txt
cp original.txt restored.txt
openssl dgst -sha256 -verify publisher.pub -signature release.sig restored.txt
```

Expected:
1. success,
2. failure,
3. success.
   
Bridge to Part A:
- firewall controls *reachability*,
- signatures control *authenticity*
- - neither substitutes for the other.

---

# Lesson 2 (120 min)

| Minutes | Part                                                      |
| ------- | --------------------------------------------------------- |
| 0-5     | Framing: detect bad traffic (A), decide whom to trust (B) |
| 5-55    | Part A - Suricata IDS on offline PCAPs                    |
| 55-65   | Break                                                     |
| 65-115  | Part B - TLS trust diagnosis                              |
| 115-120 | Exit ticket                                               |

## Lesson 2A - IDS with Suricata, offline (50 min)

Uses the repository datasets (`datasets/pcap/ids-calibration.pcap`,
`ids-test.pcap`, labels in `datasets/labels/`, `tools/ids_metrics.py`).

> No live traffic, no inline IPS.

### Timeline

| Minutes | Part                                          |
| ------- | --------------------------------------------- |
| 5-13    | IDS vs IPS signatures false positives         |
| 13-28   | baseline rule on calibration \ inspect alerts |
| 28-40   | find false positives, tuned rule               |
| 40-52   | held-out test + metrics                       |
| 52-55   | discussion.                                   |

Preparation

```sh
brew install suricata jq
```

```sh
CFG="$(brew --prefix)/etc/suricata/suricata.yaml"
mkdir -p work/cal-base
suricata -T -c "$CFG" -S ../v1/labs/lab04-intrusion-detection/baseline.rules
suricata -c "$CFG" -S ../v1/labs/lab04-intrusion-detection/baseline.rules \
  -r ../v1/datasets/pcap/ids-calibration.pcap -l work/cal-base
jq 'select(.event_type=="alert") | {timestamp,src_ip,src_port,dest_ip,alert}' \
  work/cal-base/eve.json
```

Correlate one alert in Wireshark (`http.request.uri contains "lab2-test-marker"`); spot benign look-alikes.

Tuned rule (students dictate; exact URI, same SID, rev bumped):
```
alert http any any -> 10.0.20.10 any (msg:"lab2 synthetic marker tuned"; flow:established,to_server; http.uri; content:"/lab2-test-marker"; startswith; endswith; sid:1000001; rev:2;)
```
Rerun calibration into `work/cal-tuned`; false positives should vanish.

Held-out evaluation, both rules:

```sh
for r in baseline tuned; do
  mkdir -p work/test-$r
  suricata -c "$CFG" -S ../v1/labs/lab04-intrusion-detection/$r.rules \
    -r ../v1/datasets/pcap/ids-test.pcap -l ../v1/work/test-$r
  python3 ../v1/tools/ids_metrics.py --labels ../v1/datasets/labels/ids-test.csv \
    --eve ../v1/work/test-$r/eve.json --sid 1000001
done
```

Compare TP/TN/FP/FN, precision, recall, F1. Teach: tune on calibration only
(data leakage), class imbalance, synthetic markers ≠ real attacks, HTTPS
hides the URI from a passive sensor (bridge to Part B), sensor placement.
Fallback without Suricata: tshark/Wireshark filters + manual flow counting.

## Lesson 2B - Should a host trust this HTTPS server? (50 min)

Teacher runs HTTPS on 127.0.0.1:8443, certificate SAN `DNS:localhost`,
issued by a classroom CA trusted only via curl `--cacert`. No Keychain changes.

Timeline: 65-73 client/server/CA, expected hostname, trust anchor ·
73-85 inspect certificate fields · 85-93 request 1 (default trust) ·
93-103 request 2 (lab CA) · 103-112 request 3 (IP host) · 112-115 matrix.

Prepare certificates before class (keep folder open; in class show the three
inspection commands):

```sh
lab2_dir=$(mktemp -d); cd "$lab2_dir"; umask 077
cat > ca.cnf <<'CONFIG'
[req]
distinguished_name = dn
prompt = no
x509_extensions = ca_ext
[dn]
CN = 108931 Classroom CA
[ca_ext]
basicConstraints = critical,CA:TRUE,pathlen:0
keyUsage = critical,keyCertSign,cRLSign
subjectKeyIdentifier = hash
CONFIG
cat > server.ext <<'CONFIG'
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature,keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:localhost
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer
CONFIG
openssl req -new -x509 -newkey rsa:2048 -nodes -sha256 -days 7 \
  -config ca.cnf -keyout ca.key -out ca.crt
openssl req -new -newkey rsa:2048 -nodes -sha256 -subj '/CN=localhost' \
  -keyout server.key -out server.csr
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key \
  -CAcreateserial -sha256 -days 7 -extfile server.ext -out server.crt
openssl x509 -in server.crt -noout -subject -issuer
openssl x509 -in server.crt -noout -text | sed -n '/Subject Alternative Name/,+1p'
pwd
```

Server (first Terminal tab, foreground):

```sh
python3 - <<'PY'
from http.server import BaseHTTPRequestHandler, HTTPServer
import ssl
class LabHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = b"108931 HTTPS lab\n"
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
with HTTPServer(("127.0.0.1", 8443), LabHandler) as server:
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("server.crt", "server.key")
    server.socket = context.wrap_socket(server.socket, server_side=True)
    print("Serving HTTPS on 127.0.0.1:8443", flush=True)
    server.serve_forever()
PY
```

Requests (second tab, same folder; predict before each):
```sh
# 1 default trust -> certificate trust error (lab CA not in trust store)
curl -q -fsS --noproxy '*' --max-time 5 \
  --resolve localhost:8443:127.0.0.1 https://localhost:8443/
# 2 supply lab CA -> 108931 HTTPS lab, HTTP 200
curl -q -fsS --noproxy '*' --max-time 5 --cacert ca.crt \
  --resolve localhost:8443:127.0.0.1 -w '\nHTTP %{http_code}\n' \
  https://localhost:8443/
# 3 same CA, IP host -> hostname/IP verification error (no IP SAN)
curl -q -fsS --noproxy '*' --max-time 5 --cacert ca.crt \
  https://127.0.0.1:8443/
```
Error wording varies with curl's TLS backend - rehearse and save outputs.
Ctrl-C stops the server. If 8443 is busy, change port everywhere including
`--resolve`. Exit ticket: three-row matrix (host, trust source, result,
explanation) + what the successful handshake does and does not establish.
Bridge: Part A's sensor cannot see inside this TLS session; detection and
encryption must be designed together.

## If the live setup fails

Project saved outputs; reveal one variable at a time after the class votes;
keep the same exit tickets. Lesson 1A fallback: policy matrix on the board
with saved counter/state output. Lesson 2A fallback: Wireshark filters.
