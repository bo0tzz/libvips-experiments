// Feasibility probe: can pure-Rust decoders read the BMP / PSD samples? Prints one line per file.
use std::fs;
fn main() {
    for path in std::env::args().skip(1) {
        let data = fs::read(&path).unwrap();
        let r = if path.to_lowercase().ends_with(".psd") {
            let mut d = zune_psd::PSDDecoder::new(zune_core::bytestream::ZCursor::new(&data[..]));
            match d.decode() {
                Ok(_) => {
                    let (w, h) = d.dimensions().unwrap_or((0, 0));
                    format!("ok {w}x{h} {:?} {:?}", d.colorspace(), d.bit_depth())
                }
                Err(e) => format!("FAIL {e:?}"),
            }
        } else {
            match image::load_from_memory_with_format(&data, image::ImageFormat::Bmp) {
                Ok(i) => format!("ok {}x{} {:?}", i.width(), i.height(), i.color()),
                Err(e) => format!("FAIL {e}"),
            }
        };
        let r: String = r.chars().take(120).collect();
        println!("{}\t{}", std::path::Path::new(&path).file_stem().unwrap().to_string_lossy(), r);
    }
}
