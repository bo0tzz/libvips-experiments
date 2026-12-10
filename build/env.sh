# Sourced by the build scripts: env.sh <rust target triple>
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TRIPLE=${1:?usage: <script> <target triple>}

case $TRIPLE in
  x86_64-unknown-linux-gnu) ZIG_TARGET=x86_64-linux-gnu.2.28 CPU=x86_64 ;;
  *) echo "no bundle recipe for target $TRIPLE" >&2; exit 1 ;;
esac

WORK=${WORK:-$ROOT/work}
DL=$WORK/dl
TC=$WORK/toolchain/$TRIPLE
SRC=$WORK/src/$TRIPLE
PREFIX=$WORK/prefix/$TRIPLE
DIST=$WORK/dist/$TRIPLE
LOGS=$WORK/logs/$TRIPLE
JOBS=${JOBS:-$(nproc)}
