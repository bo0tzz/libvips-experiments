//! Stand-in for librsvg: a Rust staticlib with a C ABI that really uses std
//! (heap, formatting, threads, unwinding caught at the boundary).
use std::panic::catch_unwind;

#[no_mangle]
pub extern "C" fn rsvg_stub_render(n: u32) -> u64 {
    catch_unwind(|| {
        if n == u32::MAX {
            panic!("too many elements");
        }
        let text: Vec<String> = (0..n).map(|i| format!("<rect x=\"{i}\"/>")).collect();
        let joined = text.join("");
        let handle = std::thread::spawn(move || joined.bytes().map(u64::from).sum::<u64>());
        handle.join().unwrap()
    })
    .unwrap_or(0)
}
