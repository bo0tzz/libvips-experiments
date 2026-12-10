use std::path::PathBuf;
use std::{env, fs};

fn main() {
    println!("cargo:rerun-if-env-changed=VIPS_BUNDLE_DIR");
    let target = env::var("TARGET").unwrap();
    // A bundle built locally (work/dist/<target> of the build repo) wins over the published one and leaves
    // Cargo.lock alone.
    let root = env::var("VIPS_BUNDLE_DIR").ok().or_else(|| {
        // The one vips-bundle-<target> dependency that is active exports its location.
        env::vars().find(|(key, _)| key.starts_with("DEP_VIPS_BUNDLE_") && key.ends_with("_ROOT")).map(|(_, root)| root)
    });
    let Some(root) = root.map(PathBuf::from) else {
        panic!(
            "\n\nvips-bundle has no prebuilt libvips for `{target}`.\nBundles exist for: @TARGETS@.\n\
             Turn off the feature that needs libvips for this target, or point VIPS_BUNDLE_DIR at a bundle built for it.\n\n"
        );
    };
    let name = match env::var("CARGO_CFG_TARGET_OS").unwrap().as_str() {
        "macos" => "libvips-bundle.dylib",
        _ => "libvips-bundle.so",
    };
    let source = root.join("lib").join(name);
    println!("cargo:rerun-if-changed={}", source.display());

    // cargo puts search paths inside the target directory on the loader path of `cargo run` and `cargo test`,
    // so the copy is what lets tests find the library.
    let out = PathBuf::from(env::var("OUT_DIR").unwrap());
    let library = out.join(name);
    fs::copy(&source, &library).unwrap_or_else(|error| panic!("cannot copy {}: {error}", source.display()));
    println!("cargo:rustc-link-search=native={}", out.display());

    // For dependents: DEP_VIPS_BUNDLE_LIBRARY is the file to ship next to whatever links it.
    println!("cargo:library={}", library.display());
    println!("cargo:include={}", root.join("include").display());
}
