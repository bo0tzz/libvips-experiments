//! Option C: render an SVG with resvg and hand the pixels to libvips.
//!
//! Written so it could move into `native_core` with little change: `render` is the decoder,
//! `vips::owned` is a copy of Immich's helper of the same name, `is_svg` is the sniff that would
//! route a file away from libvips' `svgload`.

pub mod vips;

use std::io::Read;

use resvg::tiny_skia::{Pixmap, Transform};
use resvg::usvg::{self, fontdb, FontdbResolver, ImageHrefResolver, ImageKind, Options, Resolvers, Tree};

#[derive(Debug)]
pub struct Error(pub String);

impl std::fmt::Display for Error {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for Error {}

pub type Result<T> = std::result::Result<T, Error>;

#[derive(Clone, Copy, Debug)]
pub struct Limits {
    /// The document after any gzip is undone. libvips' `svgload` refuses more than 10 MB unless
    /// it runs unlimited, which Immich turns on for every loader; a photo embedded in an SVG
    /// easily passes 10 MB, so the bound here is looser.
    pub max_bytes: usize,
    /// The canvas resvg allocates in one piece, as RGBA8.
    pub max_pixels: u64,
}

impl Default for Limits {
    fn default() -> Self {
        Self {
            max_bytes: 64 * 1024 * 1024,
            // 100 MP is 400 MB of RGBA8, about what one full-size decode of a large photo costs.
            max_pixels: 100_000_000,
        }
    }
}

/// The same sniff as libvips' `vips_foreign_load_svg_is_a`: `<svg` within the first kilobyte,
/// after undoing gzip.
pub fn is_svg(head: &[u8]) -> bool {
    const HEADER: usize = 1000;
    let mut buf = Vec::with_capacity(HEADER);
    let text: &[u8] = if head.starts_with(&[0x1f, 0x8b]) {
        let _ = flate2::read::GzDecoder::new(head)
            .take(HEADER as u64)
            .read_to_end(&mut buf);
        &buf
    } else {
        &head[..head.len().min(HEADER)]
    };
    // libvips also requires the bytes before `<svg` to be printable, so binary files that happen
    // to contain it are not matched.
    let Some(at) = text.windows(4).position(|w| w == b"<svg") else {
        return false;
    };
    text[..at]
        .iter()
        .all(|&c| c.is_ascii_graphic() || c.is_ascii_whitespace() || c >= 0x80)
}

/// Undoes gzip, refusing to inflate past the limit (usvg's own inflate has none).
fn inflate<'a>(data: &'a [u8], limits: &Limits) -> Result<std::borrow::Cow<'a, [u8]>> {
    if !data.starts_with(&[0x1f, 0x8b]) {
        if data.len() > limits.max_bytes {
            return Err(Error(format!("SVG is larger than {} bytes", limits.max_bytes)));
        }
        return Ok(data.into());
    }
    let mut out = Vec::new();
    flate2::read::GzDecoder::new(data)
        .take(limits.max_bytes as u64 + 1)
        .read_to_end(&mut out)
        .map_err(|e| Error(format!("malformed svgz: {e}")))?;
    if out.len() > limits.max_bytes {
        return Err(Error(format!("SVG inflates past {} bytes", limits.max_bytes)));
    }
    Ok(out.into())
}

/// Fonts are the files in one directory, the ones the image ships; nothing is read from the
/// host's fontconfig. The generic families must name one of them, or text that asks for
/// `serif` (the default) is dropped.
pub fn fonts(dir: &str, serif: &str, sans_serif: &str, monospace: &str) -> FontdbResolver {
    let (dir, serif, sans, mono) = (
        dir.to_owned(),
        serif.to_owned(),
        sans_serif.to_owned(),
        monospace.to_owned(),
    );
    FontdbResolver::new(move || {
        let mut db = fontdb::Database::new();
        db.load_fonts_dir(&dir);
        db.set_serif_family(serif);
        db.set_sans_serif_family(sans);
        db.set_monospace_family(mono);
        // cursive and fantasy fall back to serif.
        db
    })
}

/// Embedded `data:` images only. usvg's default also reads any path the document names, absolute
/// ones included, which would let an upload pull another user's file into its thumbnail.
fn images<'a>() -> ImageHrefResolver<'a> {
    ImageHrefResolver {
        // PNG, JPEG, GIF, WebP and nested SVG; a nested SVG is parsed with `from_data_nested`,
        // which ignores its external links.
        resolve_data: ImageHrefResolver::default_data_resolver(),
        resolve_string: Box::new(|_href, _opts, _resolvers| -> Option<ImageKind> { None }),
    }
}

pub fn options() -> Options {
    Options {
        // libvips renders SVG at 72 DPI, so absolute units (mm, in, pt) keep the size they
        // have in Immich today. resvg's default is CSS's 96.
        dpi: 72.0,
        // No directory to resolve relative paths against.
        resources_dir: None,
        ..Options::default()
    }
}

pub fn parse(data: &[u8], fonts: &FontdbResolver, limits: &Limits) -> Result<Tree> {
    let data = inflate(data, limits)?;
    let resolvers = Resolvers {
        image_href: images(),
        font: fonts,
    };
    Tree::from_data(&data, &options(), &resolvers).map_err(|e| Error(format!("resvg: {e}")))
}

/// The size `svgload` reports, which is what Immich stores as the asset's dimensions.
pub fn dimensions(tree: &Tree) -> (u32, u32) {
    // Rounded up, as `svgload` does; usvg's `to_int_size` rounds to nearest, which reports
    // 585 where Immich stores 586 for a 585.4 px wide document.
    let size = tree.size();
    (size.width().ceil() as u32, size.height().ceil() as u32)
}

pub struct Rendered {
    /// Unpremultiplied RGBA8 in sRGB, the layout `svgload` produces.
    pub rgba: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

/// Renders at the size Immich's decode asks for: the shorter side brought down to `size`
/// (`Fit::Outside`), never up. With no size, at the natural size, as `svgload` does.
pub fn render(tree: &Tree, size: Option<u32>, limits: &Limits) -> Result<Rendered> {
    let natural = tree.size();
    let scale = size
        .map(|size| size as f32 / natural.width().min(natural.height()))
        .filter(|&scale| scale < 1.0)
        .unwrap_or(1.0);
    let width = (natural.width() * scale).ceil().max(1.0) as u32;
    let height = (natural.height() * scale).ceil().max(1.0) as u32;
    if u64::from(width) * u64::from(height) > limits.max_pixels {
        return Err(Error(format!(
            "SVG canvas {width}x{height} is over {} pixels",
            limits.max_pixels
        )));
    }
    let mut pixmap =
        Pixmap::new(width, height).ok_or_else(|| Error(format!("no canvas {width}x{height}")))?;
    resvg::render(tree, Transform::from_scale(scale, scale), &mut pixmap.as_mut());
    Ok(Rendered {
        rgba: pixmap.take_demultiplied(),
        width,
        height,
    })
}

/// Peak resident set size of this process, in MiB.
pub fn max_rss_mib() -> f64 {
    // SAFETY: getrusage writes into the zeroed struct it is given.
    unsafe {
        let mut usage: libc::rusage = std::mem::zeroed();
        libc::getrusage(libc::RUSAGE_SELF, &mut usage);
        usage.ru_maxrss as f64 / 1024.0
    }
}

pub use usvg::Tree as SvgTree;
