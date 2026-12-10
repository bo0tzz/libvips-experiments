#!/usr/bin/env bash
# Times both renderers on each sample, at Immich's preview decode size (1440, Fit::Outside) and at
# the natural size (size 0, the full-size path), three runs each, one at a time.
# Prints: sample size renderer median_ms max_rss_mib natural out (or the error).
set -u
export LD_LIBRARY_PATH=/workspace/work/.tools/env/lib
export FONTCONFIG_FILE=/workspace/work/fidelity/fonts.conf
BIN=/workspace/work/svg-proof/target/release/svg2vips
FONTS=/workspace/tmp/resvg/crates/resvg/tests/fonts
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$here/out"
printf "%-30s %5s %6s %10s %8s %12s %12s\n" sample size engine median_ms rss_mib natural out
for f in "$here"/samples/*.svg; do
  for size in 1440 0; do
    for r in rsvg resvg; do
      ms=(); rss=0; info=""
      for i in 1 2 3; do
        line=$( (ulimit -v 2621440; timeout 120 "$BIN" $r "$f" "$here/out/$r-$size-$(basename "${f%.svg}").png" $size "$FONTS") 2>/dev/null)
        if ! echo "$line" | grep -q '"ok":true'; then info="FAILED: $(echo "${line:-timeout/killed}" | grep -o '"error":"[^"]*' | cut -c10-90)"; [ -z "$line" ] && info="FAILED: timeout 120 s or killed"; break; fi
        ms+=("$(echo "$line" | grep -o '"ms":[0-9.]*' | cut -d: -f2)")
        r2=$(echo "$line" | grep -o '"max_rss_mib":[0-9.]*' | cut -d: -f2); rss=$(echo "$rss $r2" | awk '{print ($2>$1)?$2:$1}')
        info="$(echo "$line" | grep -o '"natural":\[[0-9,]*\]' | cut -d: -f2) $(echo "$line" | grep -o '"out":\[[0-9,]*\]' | cut -d: -f2)"
      done
      if [ ${#ms[@]} -gt 0 ]; then med=$(printf "%s\n" "${ms[@]}" | sort -n | sed -n 2p); [ -z "$med" ] && med=${ms[0]}; else med="-"; fi
      printf "%-30s %5s %6s %10s %8s  %s\n" "$(basename "$f")" "$size" "$r" "$med" "$rss" "$info"
    done
  done
done
