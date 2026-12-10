/* Stand-in for libvips' svgload: C code inside libvips.a that calls into the Rust staticlib. */
#include <stdint.h>
extern uint64_t rsvg_stub_render(uint32_t n);
uint64_t vips_stub_svgload(uint32_t n) { return rsvg_stub_render(n) + 1; }
