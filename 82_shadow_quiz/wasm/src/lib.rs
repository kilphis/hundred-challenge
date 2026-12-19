//! 影の長さクイズの計算部分。wasm-bindgen なしの素の extern "C"。
//! 点列は線形メモリ上の f64 配列で渡す(JS が ptr から Float64Array で読む)。
mod defs;
use defs::SHAPES;

const RAD: f64 = std::f64::consts::PI / 180.0;

/// 今の出題: 図形 id と、見えない変換(回転・裏返し・平行移動)
struct Round {
    id: usize,
    pts: Vec<(f64, f64)>,
    rot: f64,
    flip: bool,
}

static mut ROUND: Option<Round> = None;
static mut BUF: [f64; 32] = [0.0; 32]; // 点の受け渡し用(最大 16 点)
static mut RNG: u32 = 1;

fn next_f64() -> f64 {
    unsafe {
        let mut x = RNG;
        x ^= x << 13;
        x ^= x >> 17;
        x ^= x << 5;
        RNG = x;
        x as f64 / u32::MAX as f64
    }
}

/// 方向 t(ラジアン)に落とした影の長さ
fn width(pts: &[(f64, f64)], t: f64) -> f64 {
    let (c, s) = (t.cos(), t.sin());
    let mut lo = f64::INFINITY;
    let mut hi = f64::NEG_INFINITY;
    for &(x, y) in pts {
        let v = x * c + y * s;
        lo = lo.min(v);
        hi = hi.max(v);
    }
    hi - lo
}

fn half_perimeter_of(pts: &[(f64, f64)]) -> f64 {
    let n = pts.len();
    let mut sum = 0.0;
    for i in 0..n {
        let (a, b) = (pts[i], pts[(i + 1) % n]);
        sum += ((a.0 - b.0).powi(2) + (a.1 - b.1).powi(2)).sqrt();
    }
    sum / 2.0
}

#[no_mangle]
pub extern "C" fn shape_count() -> u32 {
    SHAPES.len() as u32
}

/// 出題する。seed から図形・回転・裏返し・平行移動を決め、答えの id を返す。
#[no_mangle]
pub extern "C" fn new_round(seed: u32) -> u32 {
    unsafe {
        RNG = seed.max(1);
    }
    for _ in 0..4 {
        next_f64();
    }
    let id = (next_f64() * SHAPES.len() as f64) as usize % SHAPES.len();
    let rot = next_f64() * 360.0;
    let flip = next_f64() < 0.5;
    let (dx, dy) = (next_f64() * 0.3 - 0.15, next_f64() * 0.3 - 0.15);
    let pts = SHAPES[id]
        .iter()
        .map(|&(x, y)| {
            let x = if flip { -x } else { x };
            let (c, s) = ((rot * RAD).cos(), (rot * RAD).sin());
            (x * c - y * s + dx, x * s + y * c + dy)
        })
        .collect();
    unsafe {
        ROUND = Some(Round { id, pts, rot, flip });
    }
    id as u32
}

fn round() -> &'static Round {
    unsafe { (*std::ptr::addr_of!(ROUND)).as_ref().expect("new_round が先") }
}

/// 今の出題の、光の向き deg 度での影の長さ
#[no_mangle]
pub extern "C" fn measure(deg: f64) -> f64 {
    width(&round().pts, deg * RAD)
}

/// 候補 id(変換なし)の W(deg)。解説の重ね描き用
#[no_mangle]
pub extern "C" fn cand_width(id: u32, deg: f64) -> f64 {
    width(SHAPES[id as usize], deg * RAD)
}

/// 周の半分(線分は往復で数えるので長さそのもの)。Δ = ½∫₀^π W dθ に一致する
#[no_mangle]
pub extern "C" fn half_perimeter(id: u32) -> f64 {
    half_perimeter_of(SHAPES[id as usize])
}

/// 候補 id の点を BUF に書き、点の数を返す(ptr は buf_ptr())
#[no_mangle]
pub extern "C" fn cand_points(id: u32) -> u32 {
    fill(SHAPES[id as usize])
}

/// 今の出題の(変換後の)点を BUF に書き、点の数を返す
#[no_mangle]
pub extern "C" fn round_points() -> u32 {
    fill(&round().pts)
}

#[no_mangle]
pub extern "C" fn round_rot() -> f64 {
    round().rot
}

#[no_mangle]
pub extern "C" fn round_flip() -> u32 {
    round().flip as u32
}

#[no_mangle]
pub extern "C" fn buf_ptr() -> *const f64 {
    std::ptr::addr_of!(BUF) as *const f64
}

fn fill(pts: &[(f64, f64)]) -> u32 {
    unsafe {
        let buf = &mut *std::ptr::addr_of_mut!(BUF);
        for (i, &(x, y)) in pts.iter().enumerate() {
            buf[2 * i] = x;
            buf[2 * i + 1] = y;
        }
    }
    pts.len() as u32
}

#[cfg(test)]
mod tests {
    use super::*;

    fn curve(id: usize, flip_shift: f64) -> Vec<f64> {
        (0..180).map(|d| width(SHAPES[id], (d as f64 + flip_shift) * RAD)).collect()
    }

    /// 回転(グラフの横ずれ)を許して、2つの図形のグラフの最小の食い違いを測る
    fn min_gap(a: usize, b: usize) -> f64 {
        let ca = curve(a, 0.0);
        (0..180)
            .map(|s| {
                let cb = curve(b, s as f64);
                ca.iter().zip(&cb).map(|(x, y)| (x - y).abs()).fold(0.0, f64::max)
            })
            .fold(f64::INFINITY, f64::min)
    }

    #[test]
    fn candidates_are_distinguishable() {
        for a in 0..SHAPES.len() {
            for b in a + 1..SHAPES.len() {
                let g = min_gap(a, b);
                assert!(g > 0.05, "図形 {a} と {b} のグラフがほぼ重なる(食い違い {g:.3})");
            }
        }
    }

    #[test]
    fn mean_width_is_half_perimeter() {
        for (id, pts) in SHAPES.iter().enumerate() {
            let n = 3600;
            let dth = std::f64::consts::PI / n as f64;
            let delta: f64 = (0..n).map(|i| width(pts, (i as f64 + 0.5) * dth)).sum::<f64>() * dth / 2.0;
            let want = half_perimeter_of(pts);
            assert!((delta - want).abs() < 2e-3, "図形 {id}: Δ={delta} 周の半分={want}");
        }
    }

    #[test]
    fn rotation_flip_translation_keep_curve_shape() {
        let id = new_round(12345) as usize;
        let a: Vec<f64> = (0..180).map(|d| measure(d as f64)).collect();
        let mean_a = a.iter().sum::<f64>() / 180.0;
        let mean_c = curve(id, 0.0).iter().sum::<f64>() / 180.0;
        assert!((mean_a - mean_c).abs() < 1e-3, "回転・裏返し・平行移動で W の平均は変わらない");
    }
}
