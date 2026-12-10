//! Shows what usvg's *default* image resolver does with an SVG that names a file by path:
//! it prints whether the parsed tree contains a raster image (i.e. the file was read).
//!
//!   default_resolver <in.svg>

use resvg::usvg::{self, Node, Options, Resolvers, Tree};

fn has_image(group: &usvg::Group) -> bool {
    group.children().iter().any(|node| match node {
        Node::Image(_) => true,
        Node::Group(g) => has_image(g),
        _ => false,
    })
}

fn main() {
    let path = std::env::args().nth(1).expect("an SVG");
    let data = std::fs::read(&path).unwrap();
    // As the resvg examples do: resources_dir is the SVG's own directory, default resolvers.
    let opt = Options {
        resources_dir: std::fs::canonicalize(&path)
            .ok()
            .and_then(|p| p.parent().map(|p| p.to_path_buf())),
        ..Options::default()
    };
    let tree = Tree::from_data(&data, &opt, &Resolvers::default()).unwrap();
    println!("{path}: external image loaded with default resolver = {}", has_image(tree.root()));
}
