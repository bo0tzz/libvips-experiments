fn main() {
    let dir = std::env::var("INNER_DIR").expect("INNER_DIR");
    let lib = std::env::var("INNER_LIB").unwrap_or_else(|_| "inner".into());
    println!("cargo:rustc-link-search=native={dir}");
    println!("cargo:rustc-link-lib=static={lib}");
    println!("cargo:rerun-if-env-changed=INNER_DIR");
    println!("cargo:rerun-if-env-changed=INNER_LIB");
}
