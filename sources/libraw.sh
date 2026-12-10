autoreconf --install
# zig has no OpenMP runtime.
autotools_install --disable-examples --disable-openmp
