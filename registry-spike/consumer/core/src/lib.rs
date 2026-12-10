/// The bundled libvips version, when built with `server`.
pub fn vips_version() -> Option<i32> {
    #[cfg(feature = "server")]
    return Some(vips_bundle::version());
    #[cfg(not(feature = "server"))]
    None
}
