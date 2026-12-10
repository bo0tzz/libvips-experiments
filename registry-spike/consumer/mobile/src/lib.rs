#[unsafe(no_mangle)]
pub extern "C" fn mobile_vips_version() -> i32 {
    core::vips_version().unwrap_or(-1)
}
