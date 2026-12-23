//// 分数。約分済みで分母は正。0 は Frac(0, 1)。BEAM の Int は桁あふれしない

import gleam/int

pub type Frac {
  Frac(n: Int, d: Int)
}

pub fn of_int(n: Int) -> Frac {
  Frac(n, 1)
}

fn gcd(a: Int, b: Int) -> Int {
  case b {
    0 -> int.absolute_value(a)
    _ -> gcd(b, a % b)
  }
}

/// 約分して符号を分子に持たせる。分母が 0 なら Error
fn make(n: Int, d: Int) -> Result(Frac, Nil) {
  case d {
    0 -> Error(Nil)
    _ -> {
      let g = gcd(n, d)
      let #(n2, d2) = case d < 0 {
        True -> #(-n / g, -d / g)
        False -> #(n / g, d / g)
      }
      Ok(Frac(n2, d2))
    }
  }
}

/// op は "+" "-" "*" "/"。ゼロ割と知らない op は Error
pub fn apply(a: Frac, op: String, b: Frac) -> Result(Frac, Nil) {
  case op {
    "+" -> make(a.n * b.d + b.n * a.d, a.d * b.d)
    "-" -> make(a.n * b.d - b.n * a.d, a.d * b.d)
    "*" -> make(a.n * b.n, a.d * b.d)
    "/" ->
      case b.n {
        0 -> Error(Nil)
        _ -> make(a.n * b.d, a.d * b.n)
      }
    _ -> Error(Nil)
  }
}

/// "7" / "7/3" / "-7/3"
pub fn show(f: Frac) -> String {
  case f.d {
    1 -> int.to_string(f.n)
    _ -> int.to_string(f.n) <> "/" <> int.to_string(f.d)
  }
}
