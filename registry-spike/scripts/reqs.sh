#!/bin/sh
# reqs.sh reset | show — clear or print the static servers' request logs
L=$(dirname "$0")/../logs
case "$1" in reset) : > $L/index.log; : > $L/assets.log; : > $L/blob.log ;; *) cat $L/index.log $L/assets.log $L/blob.log | sed 's/^/    /' ;; esac
