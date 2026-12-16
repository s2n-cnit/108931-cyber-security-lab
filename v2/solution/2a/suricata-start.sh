#!/bin/bash

V1_PATH="../v1"
CFG="$(brew --prefix)/etc/suricata/suricata.yaml"

mkdir -p $VI_PATH/work/cal-base

suricata -T -c "$CFG" -S $VI_PATH/labs/lab04-intrusion-detection/baseline.rules

suricata -c "$CFG" -S $V1_PATH/labs/lab04-intrusion-detection/baseline.rules \
    -r $V1_PATH/datasets/pcap/ids-calibration.pcap -l $V1_PATH/work/cal-base

jq 'select(.event_type=="alert") | {timestamp,src_ip,src_port,dest_ip,alert}' $V1_PATH/work/cal-base/eve.json
