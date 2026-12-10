extern "C" { fn vips_smoke() -> i32; }
#[no_mangle]
pub extern "C" fn rust_vips_smoke() -> i32 { unsafe { vips_smoke() } }
