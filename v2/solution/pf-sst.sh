#!/bin/bash

sudo pfctl -a lab1 -f lab1.pf
sudo pfctl -E                 # if pf was disabled; note the token
sudo pfctl -a lab1 -s rules -v
