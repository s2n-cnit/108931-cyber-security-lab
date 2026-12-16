#!/bin/bash

V1_DIR="../v1"

for r in baseline tuned; do
  mkdir -p work/test-$r
  
  suricata -c "$CFG" -S $V1_DIR/labs/lab04-intrusion-detection/$r.rules \
    -r $V1_DIR/datasets/pcap/ids-test.pcap -l $V1_DIR/work/test-$r
  
  python3 $V1_DIR/tools/ids_metrics.py --labels $V1_DIR/datasets/labels/ids-test.csv \
    --eve $V1_DIR/work/test-$r/eve.json --sid 1000001
done
