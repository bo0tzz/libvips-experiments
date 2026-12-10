#!/usr/bin/env bash
# Renders each hostile sample with both renderers under a 60 s / 2.5 GiB address-space cap (the pod has 4 GiB) and records the JSON
# line (or the exit status when the process was killed), plus whether a beacon server saw a request.
set -u
. /workspace/work/env.sh
export LD_LIBRARY_PATH=/workspace/work/.tools/env/lib
export FONTCONFIG_FILE=/workspace/work/fidelity/fonts.conf
BIN=/workspace/work/svg-proof/target/release/svg2vips
FONTS=/workspace/tmp/resvg/crates/resvg/tests/fonts
here=$(cd "$(dirname "$0")" && pwd)
out=$here/out; rm -rf "$out"; mkdir -p "$out"
# A listener on the port the samples point at; any connection is logged.
( while true; do /workspace/work/.tools/env/bin/python -I -c '
import socket,sys
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(("127.0.0.1",18080)); s.listen()
while True:
    c,_=s.accept(); d=c.recv(4096); print("BEACON HIT:", d.split(b"\r\n")[0].decode(errors="replace"), flush=True); c.close()
' >> "$out/beacon.log" 2>&1; done ) &
beacon=$!
sleep 1
for f in "$here"/samples/*.svg "$here"/samples/*.svgz; do
  name=$(basename "$f")
  for r in resvg rsvg; do
    line=$( (ulimit -v 2621440; timeout 60 "$BIN" $r "$f" "$out/$r-${name%.*}.png" "${SIZE:-0}" "$FONTS") 2>"$out/$r-${name%.*}.stderr")
    status=$?
    [ -n "$line" ] || line="{\"renderer\":\"$r\",\"file\":\"$name\",\"ok\":false,\"error\":\"killed or crashed, exit $status$( [ $status = 124 ] && echo ' (timeout 60 s)')\"}"
    echo "$line"
  done
done | tee "$out/results.jsonl"
kill $beacon; pkill -f "bind\(\(\"127.0.0.1\",18080" 2>/dev/null
echo "--- beacon log:"; cat "$out/beacon.log"
