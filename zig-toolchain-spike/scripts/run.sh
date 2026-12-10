#!/usr/bin/env bash
# usage: run.sh <arch> <lib>... — runs a snapshot of build.sh so edits during a build are safe; appends to logs/run-<arch>.txt
cp /workspace/work/scripts/build.sh /workspace/tmp/build-$1-$$.sh
exec mise -C /workspace/work exec -- bash /workspace/tmp/build-$1-$$.sh "$@" 2>&1 | tee -a /workspace/work/logs/run-$1.txt
