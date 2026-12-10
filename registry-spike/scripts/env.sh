# source scripts/env.sh: puts the toolchain on PATH directly (not through mise shims), so that
# CARGO_HOME can be set per experiment without mise reinstalling rustup into it.
SPIKE=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export SPIKE
export PATH="$(rustup +1.99.1 which cargo | xargs dirname):$(mise where zig)/bin:$(dirname "$(mise which python3)"):$SPIKE/.tools/bin:$PATH"
