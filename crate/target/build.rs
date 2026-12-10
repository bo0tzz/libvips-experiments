use std::env;

fn main() {
    let target = env::var("TARGET").unwrap();
    assert!(target == "@TRIPLE@", "@NAME@ holds libvips for @TRIPLE@ and cannot link into {target}");
    // Read by vips-bundle's build script.
    println!("cargo:root={}", env::var("CARGO_MANIFEST_DIR").unwrap());
}
