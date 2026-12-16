#!/bin/bash

ext="127.0.0.2"
web="127.0.0.3"
app="127.0.0.4"
admin="127.0.0.5"

sudo ifconfig lo0 -alias $ext
sudo ifconfig lo0 -alias $web
sudo ifconfig lo0 -alias $app
sudo ifconfig lo0 -alias $admin

sudo ifconfig lo0
