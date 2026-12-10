//! Stands in for librsvg: a Rust static library with a C ABI that uses std (alloc, fmt, panics, threads).
use std::collections::HashMap;

#[no_mangle]
pub extern "C" fn inner_render(n: u32) -> u32 {
    let mut map = HashMap::new();
    for i in 0..n {
        map.insert(format!("k{i}"), i * 2);
    }
    let caught = std::panic::catch_unwind(|| {
        if n == 7 {
            panic!("inner panic");
        }
    });
    let handle = std::thread::spawn(move || map.values().sum::<u32>());
    handle.join().unwrap() + caught.is_err() as u32
}
