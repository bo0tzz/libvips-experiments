use std::env;
fn main() {
    // VIPS_PREFIX: out/<arch>; VIPS_LIBS: space-separated static lib names in link order
    let prefix = env::var("VIPS_PREFIX").unwrap();
    println!("cargo:rustc-link-search=native={prefix}/lib");
    for l in env::var("VIPS_LIBS").unwrap().split_whitespace() {
        if let Some(s) = l.strip_prefix("dylib=") { println!("cargo:rustc-link-lib=dylib={s}"); }
        else if let Some(s) = l.strip_prefix("whole=") { println!("cargo:rustc-link-lib=static:+whole-archive={s}"); }
        else { println!("cargo:rustc-link-lib=static={l}"); }
    }
    for extra in env::var("VIPS_EXTRA_SEARCH").unwrap_or_default().split_whitespace() {
        println!("cargo:rustc-link-search=native={extra}");
    }
    println!("cargo:rerun-if-env-changed=VIPS_LIBS");
    println!("cargo:rerun-if-env-changed=VIPS_PREFIX");
}
