//! Dual-compile Rust dialect mirror of `src/lib.rt` for fast local `cargo test`.

#[derive(Copy, Clone, Debug, PartialEq, Eq)]
pub struct Point2D {
    pub x: i64,
    pub y: i64,
}

pub fn abs_diff_bounded(a: i64, b: i64) -> u64 {
    if a >= b {
        (a - b) as u64
    } else {
        (b - a) as u64
    }
}

pub fn dist_sq_micro(a: Point2D, b: Point2D) -> u64 {
    let dx = abs_diff_bounded(a.x, b.x);
    let dy = abs_diff_bounded(a.y, b.y);
    dx * dx + dy * dy
}

pub fn nearest_index(query: Point2D, path: &[Point2D]) -> usize {
    let mut best_idx = 0usize;
    let mut best_d = dist_sq_micro(query, path[0]);
    let mut i = 1usize;
    while i < path.len() {
        let d = dist_sq_micro(query, path[i]);
        if d < best_d {
            best_d = d;
            best_idx = i;
        }
        i += 1;
    }
    best_idx
}

pub fn within_radius(query: Point2D, path: &[Point2D], max_dist_sq: u64) -> bool {
    let idx = nearest_index(query, path);
    dist_sq_micro(query, path[idx]) <= max_dist_sq
}

pub fn slice_suffix(points: &[Point2D], skip: usize) -> Vec<Point2D> {
    let mut out = Vec::new();
    let len = points.len();
    let mut i = if skip < len { skip } else { len };
    while i < len {
        out.push(points[i]);
        i += 1;
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn verifies_geometry_helpers() {
        let path = [
            Point2D { x: 0, y: 0 },
            Point2D { x: 1000, y: 500 },
            Point2D { x: 2500, y: 2000 },
            Point2D { x: 4000, y: 3000 },
        ];
        assert_eq!(abs_diff_bounded(-180_000_000, 180_000_000), 360_000_000);
        assert_eq!(
            dist_sq_micro(
                Point2D { x: -180_000_000, y: -180_000_000 },
                Point2D { x: 180_000_000, y: 180_000_000 }
            ),
            259_200_000_000_000_000
        );
        assert_eq!(nearest_index(Point2D { x: 2400, y: 1900 }, &path), 2);
        assert!(within_radius(Point2D { x: 2400, y: 1900 }, &path, 25_000));
        assert!(!within_radius(Point2D { x: 2400, y: 1900 }, &path, 1_000));
        assert_eq!(slice_suffix(&path, 2), vec![path[2], path[3]]);
        assert_eq!(slice_suffix(&path, 99), vec![]);
    }
}
