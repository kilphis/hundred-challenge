// Rust: 重い荷物。指に遅れてついてくる
use std::io::{stdin, BufRead};
fn main() {
    let (mut x, mut v) = (0.0f64, 0.0f64);
    for line in stdin().lock().lines() {
        let n: Vec<f64> = line.unwrap().split(' ').map(|s| s.parse().unwrap()).collect();
        let (finger, down, dt) = (n[0], n[1], n[2]);
        let goal = if down == 1.0 { finger } else { 0.0 };
        v += ((goal - x) * 50.0 - v * 11.0) * dt;
        x = (x + v * dt).max(0.0);
        if down == 2.0 { x = 0.0; v = 0.0; }
        println!("{x:.5}");
    }
}
