#!/bin/bash

SRC=$1
DST=$2
PORT=$3

curl --noproxy '*' --interface $SRC http://$DST:$PORT
