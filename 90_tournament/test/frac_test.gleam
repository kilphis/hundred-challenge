import frac.{Frac}

pub fn reduce_test() {
  assert frac.apply(Frac(1, 2), "+", Frac(1, 2)) == Ok(Frac(1, 1))
  assert frac.apply(Frac(2, 4), "*", Frac(1, 1)) == Ok(Frac(1, 2))
  assert frac.apply(Frac(6, 1), "/", Frac(4, 1)) == Ok(Frac(3, 2))
}

pub fn sign_on_numerator_test() {
  assert frac.apply(Frac(1, 1), "/", Frac(-3, 1)) == Ok(Frac(-1, 3))
  assert frac.apply(Frac(-1, 1), "/", Frac(-3, 1)) == Ok(Frac(1, 3))
  assert frac.apply(Frac(1, 3), "-", Frac(1, 1)) == Ok(Frac(-2, 3))
}

pub fn zero_test() {
  assert frac.apply(Frac(3, 1), "-", Frac(3, 1)) == Ok(Frac(0, 1))
  assert frac.apply(Frac(0, 1), "/", Frac(5, 1)) == Ok(Frac(0, 1))
  assert frac.apply(Frac(0, 1), "*", Frac(-5, 1)) == Ok(Frac(0, 1))
}

pub fn divide_by_zero_test() {
  assert frac.apply(Frac(1, 1), "/", Frac(0, 1)) == Error(Nil)
  assert frac.apply(Frac(1, 1), "?", Frac(1, 1)) == Error(Nil)
}

pub fn four_ops_test() {
  assert frac.apply(Frac(1, 2), "+", Frac(1, 3)) == Ok(Frac(5, 6))
  assert frac.apply(Frac(1, 2), "-", Frac(1, 3)) == Ok(Frac(1, 6))
  assert frac.apply(Frac(2, 3), "*", Frac(3, 4)) == Ok(Frac(1, 2))
  assert frac.apply(Frac(2, 3), "/", Frac(4, 3)) == Ok(Frac(1, 2))
}

pub fn show_test() {
  assert frac.show(Frac(7, 1)) == "7"
  assert frac.show(Frac(7, 3)) == "7/3"
  assert frac.show(Frac(-7, 3)) == "-7/3"
  assert frac.show(Frac(0, 1)) == "0"
}
