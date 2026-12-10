//! Spike harness (not for upstream): decode a file the way the server does for a preview
//! (Bitmap::decode from a path, sRGB, strict unless SPIKE_LENIENT is set), then write the
//! full-size 8-bit sRGB RGBA output as a PAM file, and the libvips loader used to stderr.
use native_core::colour::Profile;
use native_core::image::{Bitmap, Decode, Fit, Transform};
use native_core::io::Source;
use std::io::Write;

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let (input, output) = (&args[1], &args[2]);
    let strict = std::env::var_os("SPIKE_LENIENT").is_none();
    let decode = Decode { profile: Profile::Srgb, strict, orientation: None, size: None };
    let bitmap = match Bitmap::decode(Source::File(input), &decode) {
        Ok(b) => b,
        Err(e) => {
            println!("DECODE-FAIL {e}");
            std::process::exit(1);
        }
    };
    let transform = Transform { crop: None, steps: vec![], size: None, fit: Fit::Inside };
    let (rgba, w, h) = match bitmap.rgba(&transform) {
        Ok(x) => x,
        Err(e) => {
            println!("OUTPUT-FAIL {e}");
            std::process::exit(1);
        }
    };
    let mut f = std::fs::File::create(output).unwrap();
    write!(f, "P7\nWIDTH {w}\nHEIGHT {h}\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n").unwrap();
    f.write_all(&rgba).unwrap();
    println!("ok {w}x{h} alpha={}", bitmap.has_alpha());
}
