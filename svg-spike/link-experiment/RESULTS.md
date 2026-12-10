# Rust static library inside a Rust cdylib

`inner` stands in for librsvg: a Rust `staticlib` with a C entry point (`inner_render`) that uses
std (HashMap, `format!`, a thread, `catch_unwind` around a panic). `outer` stands in for Immich's
`native_core_node`: a Rust `cdylib` that links `libinner.a` and calls it. `main.c` dlopens the cdylib,
as Node does, and calls it twice: once normally and once with a panic caught on each side.

`./run.sh <inner toolchain> <outer toolchain> <plain|localized|renamed>`; toolchains used:
1.100.1 (`stable`, links with rust-lld by default) and 1.89.0 (links with GNU ld).

- `plain`: the archive as cargo writes it (2,587 to 2,638 global symbols).
- `localized`: `ld -r --whole-archive` into one object, then `objcopy --keep-global-symbol=inner_render`.
- `renamed`: as `localized`, but first `objcopy --redefine-sym` of `rust_eh_personality` and
  `DW.ref.rust_eh_personality` to private names.

| inner | outer | outer profile | mode | result |
|---|---|---|---|---|
| 1.100.1 | 1.100.1 | release, no LTO | plain | links and runs (no member of the archive defines anything already defined) |
| 1.100.1 | 1.100.1 | **LTO + 1 CGU (Immich's profile)** | plain | **link fails**: duplicate `rust_eh_personality`, `std::panicking::EMPTY_PANIC` |
| 1.89.0 | 1.100.1 | release | plain | **link fails**: duplicate `rust_eh_personality` |
| 1.100.1 | 1.89.0 | release | plain | **link fails**: multiple definition of `rust_eh_personality` |
| 1.100.1 | 1.100.1 | release | localized | **link fails** (rust-lld): relocation refers to a symbol in a discarded section: `DW.ref.rust_eh_personality` |
| 1.89.0 | 1.100.1 | release | localized | **link fails** (rust-lld): same |
| 1.100.1 | 1.89.0 | release | localized | links (GNU ld), first call works, **segfaults** when the inner library unwinds a panic |
| any of the above | | release or LTO | renamed | links and runs, panics caught on both sides |
| 1.89.0 | 1.100.1 | LTO + 1 CGU | renamed | links and runs |

Why localising alone is not enough: the personality routine's pointer, `DW.ref.rust_eh_personality`,
lives in a COMDAT group keyed by that name. The linker merges the inner group with the outer one even
after the symbol is made local: lld then rejects the dangling reference, and GNU ld silently points the
inner library's unwind tables at the outer std's personality routine, which crashes on the first unwind
across versions.

So option A's link works, but only with a post-processing step on the bundle (partial link, rename the
personality symbols, localise everything but the C API) that has to track rustc's internals, and the
binary carries two copies of std. sharp-libvips sidesteps this by shipping a shared library linked with
a version script and `--exclude-libs`, which is not the plan for Immich.
