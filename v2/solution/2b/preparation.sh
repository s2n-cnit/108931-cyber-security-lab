lab2_dir="solution/2b/$(mktemp -d)"; cd "$lab2_dir"; umask 077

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
