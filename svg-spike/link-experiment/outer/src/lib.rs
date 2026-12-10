//! Stands in for Immich's native_core_node: a Rust cdylib that links the C-ABI static library.
extern "C" {
    fn inner_render(n: u32) -> u32;
}

#[no_mangle]
pub extern "C" fn outer_call(n: u32) -> u32 {
    let v: Vec<String> = (0..n).map(|i| i.to_string()).collect();
    let caught = std::panic::catch_unwind(|| {
        if n == 7 {
            panic!("outer panic");
        }
    });
    // SAFETY: inner_render is a plain C function from the static library.
    unsafe { inner_render(n) + v.len() as u32 + caught.is_err() as u32 }
}
