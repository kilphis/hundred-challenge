//! 入玉宣言(27点法)の判定。宣言できるのは自分の手番で、王手されておらず、
//! 玉が敵陣(3段目まで)にいて、敵陣の自駒(玉を除く)が10枚以上、点数が 先手28・後手27 以上のとき。
//! 点数は 大駒(飛・角・馬・龍)5点、ほかの駒1点、玉0点。盤上の敵陣の駒と持ち駒を数える。
use crate::shogi::*;

pub struct Decl {
    pub king_in: bool,
    pub count: u32,
    pub pts: u32,
    pub need: u32,
    pub in_check: bool,
}

impl Decl {
    pub fn ok(&self) -> bool {
        self.king_in && !self.in_check && self.count >= 10 && self.pts >= self.need
    }
}

pub fn decl_info(p: &Position, c: u8) -> Decl {
    let big = |k: u8| matches!(unpromoted(k), B | R);
    let (mut king_in, mut count, mut pts) = (false, 0, 0);
    for i in 0..81 {
        if let Some(q) = p.b[i] {
            if q.c == c && in_zone(c, i / 9) {
                if q.k == K {
                    king_in = true;
                } else {
                    count += 1;
                    pts += if big(q.k) { 5 } else { 1 };
                }
            }
        }
    }
    for k in 0..7u8 {
        pts += p.hand[c as usize][k as usize] as u32 * if big(k) { 5 } else { 1 };
    }
    Decl { king_in, count, pts, need: if c == 0 { 28 } else { 27 }, in_check: p.in_check(c) }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn start_cannot_declare() {
        let d = decl_info(&Position::start(), 0);
        assert!(!d.king_in && !d.ok());
        assert_eq!(d.pts, 0);
    }

    #[test]
    fn declare_conditions() {
        let mut p = Position { b: [None; 81], hand: [[0; 7]; 2], turn: 0 };
        p.b[0 * 9 + 4] = Some(Piece { c: 0, k: K });
        p.b[8 * 9 + 4] = Some(Piece { c: 1, k: K });
        for x in 0..9 {
            p.b[1 * 9 + x] = Some(Piece { c: 0, k: P }); // 敵陣の歩9枚
        }
        assert!(!decl_info(&p, 0).ok()); // 駒が足りない(9枚)
        p.b[2 * 9 + 0] = Some(Piece { c: 0, k: R });
        let d = decl_info(&p, 0);
        assert_eq!((d.count, d.pts), (10, 14));
        assert!(!d.ok()); // 点が足りない(28点必要)
        p.hand[0][R as usize] = 2;
        p.hand[0][B as usize] = 2;
        assert_eq!(decl_info(&p, 0).pts, 34);
        assert!(decl_info(&p, 0).ok());
        assert!(!decl_info(&p, 1).ok());
    }
}
