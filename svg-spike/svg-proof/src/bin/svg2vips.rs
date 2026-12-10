//! Renders one SVG with either renderer, the way Immich's `Bitmap::decode` would, and writes a PNG.
//!
//!   svg2vips resvg <in.svg> <out.png> [size] [fonts-dir]
//!   svg2vips rsvg  <in.svg> <out.png> [size]
//!
//! `resvg`: resvg renders straight at the decode size and libvips wraps the pixels (option C).
//! `rsvg`: libvips' `svgload` (librsvg) at the natural size, then resized by libvips, as today.
//! Prints one JSON line: natural size, output size, interpretation, time, peak RSS.

use std::time::Instant;

use rs_vips::VipsImage as Image;
use rs_vips::enums::{BandFormat, Interpretation};
use rs_vips::voption::{Setter, VOption};
use svg_proof::{Limits, vips};

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let (renderer, input, output) = (&args[1], &args[2], &args[3]);
    let size: Option<u32> = args.get(4).and_then(|s| s.parse().ok()).filter(|&s| s > 0);
    let fonts_dir = args.get(5).cloned().unwrap_or_else(|| "fonts".into());
    vips::init().unwrap();
    let start = Instant::now();
    let result = match renderer.as_str() {
        "resvg" => with_resvg(input, size, &fonts_dir),
        "rsvg" => with_rsvg(input, size),
        other => panic!("unknown renderer {other}"),
    };
    let ms = start.elapsed().as_secs_f64() * 1000.0;
    match result {
        Ok((natural, image)) => {
            image.pngsave(output).unwrap();
            println!(
                r#"{{"renderer":"{renderer}","file":"{input}","ok":true,"natural":[{},{}],"out":[{},{}],"bands":{},"interpretation":"{}","ms":{ms:.1},"max_rss_mib":{:.1}}}"#,
                natural.0,
                natural.1,
                image.get_width(),
                image.get_height(),
                image.get_bands(),
                format!("{:?}", image.get_interpretation().unwrap()),
                svg_proof::max_rss_mib()
            );
        }
        Err(error) => println!(
            r#"{{"renderer":"{renderer}","file":"{input}","ok":false,"error":{:?},"ms":{ms:.1},"max_rss_mib":{:.1}}}"#,
            error.to_string(),
            svg_proof::max_rss_mib()
        ),
    }
}

type Out = ((u32, u32), Image);

fn with_resvg(input: &str, size: Option<u32>, fonts_dir: &str) -> svg_proof::Result<Out> {
    let limits = Limits::default();
    let data = std::fs::read(input).map_err(|e| svg_proof::Error(e.to_string()))?;
    if !svg_proof::is_svg(&data) {
        return Err(svg_proof::Error("not an SVG by libvips' sniff".into()));
    }
    let fonts = svg_proof::fonts(fonts_dir, "Noto Serif", "Noto Sans", "Noto Mono");
    let tree = svg_proof::parse(&data, &fonts, &limits)?;
    let natural = svg_proof::dimensions(&tree);
    let rendered = svg_proof::render(&tree, size, &limits)?;
    drop(tree);
    let image = vips::owned(
        rendered.rgba,
        rendered.width as i32,
        rendered.height as i32,
        4,
        BandFormat::Uchar,
    )?;
    let e = |e: rs_vips::error::Error| svg_proof::Error(e.to_string());
    // vips_image_new_from_memory guesses "multiband"; svgload says sRGB, which the colour
    // handling downstream reads. The copy shares the pixels.
    let image = image
        .copy_with_opts(VOption::new().set("interpretation", Interpretation::Srgb as i32))
        .map_err(e)?;
    // What Immich does next to any decoded image: read it into memory once.
    Ok((natural, image.copy_memory().map_err(e)?))
}

fn with_rsvg(input: &str, size: Option<u32>) -> svg_proof::Result<Out> {
    let e = |e: rs_vips::error::Error| svg_proof::Error(e.to_string());
    // Immich's vips::load: the loader libvips finds, with memory and fail_on.
    let image = Image::svgload_with_opts(input, VOption::new().set("memory", true)).map_err(e)?;
    let natural = (image.get_width() as u32, image.get_height() as u32);
    let side = image.get_width().min(image.get_height()) as f64;
    let image = match size.map(|s| s as f64 / side).filter(|&s| s < 1.0) {
        Some(scale) => image.resize(scale).map_err(e)?,
        None => image,
    };
    Ok((natural, image.copy_memory().map_err(e)?))
}
