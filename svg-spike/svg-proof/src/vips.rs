//! The parts of Immich's `native_core/src/vips.rs` this proof needs, unchanged in substance.

use rs_vips::enums::BandFormat;
use rs_vips::{Vips, VipsImage as Image, bindings};

use crate::{Error, Result};

unsafe extern "C" {
    fn vips_unlimited_set(unlimited: i32);
}

/// As Immich's `vips::init`.
pub fn init() -> Result<()> {
    Vips::init("svg-proof").map_err(|e| Error(e.to_string()))?;
    Vips::cache_set_max(0);
    Vips::concurrency_set(1);
    // SAFETY: libvips is initialised and the setter takes a plain flag.
    unsafe { vips_unlimited_set(1) };
    Ok(())
}

/// Immich's `vips::owned`: libvips takes the vector and frees it with the image, no copy.
pub fn owned<T>(samples: Vec<T>, width: i32, height: i32, bands: i32, format: BandFormat) -> Result<Image> {
    unsafe extern "C" fn release<T>(samples: bindings::gpointer) {
        // SAFETY: this is the box `owned` gave libvips, handed back once.
        drop(unsafe { Box::from_raw(samples.cast::<Vec<T>>()) });
    }
    let samples = Box::new(samples);
    // SAFETY: the samples stay in their box until libvips finalises the image and releases them.
    unsafe {
        let image = bindings::vips_image_new_from_memory(
            samples.as_ptr().cast(),
            size_of_val(samples.as_slice()),
            width,
            height,
            bands,
            format as _,
        );
        if image.is_null() {
            return Err(Error("could not wrap samples".into()));
        }
        bindings::g_object_set_data_full(
            image.cast(),
            c"samples".as_ptr(),
            Box::into_raw(samples).cast(),
            Some(release::<T>),
        );
        Ok(Image::from(image))
    }
}
