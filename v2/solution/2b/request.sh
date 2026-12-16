#!/bin/bash

PAUSE_CMD='read -k 1 -s -r "?Press any key to continue..."'

# 1 default trust -> certificate trust error (lab CA not in trust store)
curl -q -fsS --noproxy '*' --max-time 5 \
  --resolve localhost:8443:127.0.0.1 https://localhost:8443/

eval $PAUSE_CMD

# 2 supply lab CA -> 108931 HTTPS lab, HTTP 200
curl -q -fsS --noproxy '*' --max-time 5 --cacert ca.crt \
  --resolve localhost:8443:127.0.0.1 -w '\nHTTP %{http_code}\n' \
  https://localhost:8443/

eval $PAUSE_CMD

# 3 same CA, IP host -> hostname/IP verification error (no IP SAN)
curl -q -fsS --noproxy '*' --max-time 5 --cacert ca.crt \
  https://127.0.0.1:8443/
