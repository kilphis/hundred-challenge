//! 将棋の規則(盤・合法手・詰み・二歩・打ち歩詰め)。サーバーだけが持ち、画面は結果を受け取る。
use std::hash::Hash;

pub const P: u8 = 0;
pub const L: u8 = 1;
pub const N: u8 = 2;
pub const S: u8 = 3;
pub const G: u8 = 4;
pub const B: u8 = 5;
pub const R: u8 = 6;
pub const K: u8 = 7;
/// 駒の種類の記号(0〜6 は持ち駒にもなる。8以上は成り駒)
pub const KIND_STR: [&str; 14] = ["P", "L", "N", "S", "G", "B", "R", "K", "+P", "+L", "+N", "+S", "+B", "+R"];

#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
pub struct Piece {
    pub c: u8, // 0 = 先手, 1 = 後手
    pub k: u8,
}

/// from = -1 は持ち駒を打つ。kind は動かす(打つ)駒の成る前の種類
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Move {
    pub from: i8,
    pub to: u8,
    pub kind: u8,
    pub promote: bool,
}

#[derive(Clone, PartialEq, Eq, Hash)]
pub struct Position {
    pub b: [Option<Piece>; 81], // 添字 = 段*9 + 列。列 0 が 9筋、段 0 が一段目
    pub hand: [[u8; 7]; 2],
    pub turn: u8,
}

pub fn promoted(k: u8) -> u8 {
    match k {
        0..=3 => k + 8,
        B => 12,
        R => 13,
        _ => k,
    }
}
pub fn unpromoted(k: u8) -> u8 {
    match k {
        8..=11 => k - 8,
        12 => B,
        13 => R,
        _ => k,
    }
}
pub fn can_promote_kind(k: u8) -> bool {
    matches!(k, P | L | N | S | B | R)
}

type D = (i8, i8);
const GOLD: &[D] = &[(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (0, 1)];
const KING: &[D] = &[(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)];
const ORTH: &[D] = &[(0, -1), (0, 1), (-1, 0), (1, 0)];
const DIAG: &[D] = &[(-1, -1), (1, -1), (-1, 1), (1, 1)];

fn steps(k: u8) -> &'static [D] {
    match k {
        P => &[(0, -1)],
        N => &[(-1, -2), (1, -2)],
        S => &[(-1, -1), (0, -1), (1, -1), (-1, 1), (1, 1)],
        G | 8..=11 => GOLD,
        K => KING,
        12 => ORTH,
        13 => DIAG,
        _ => &[],
    }
}
fn slides(k: u8) -> &'static [D] {
    match k {
        L => &[(0, -1)],
        B | 12 => DIAG,
        R | 13 => ORTH,
        _ => &[],
    }
}

pub fn in_zone(c: u8, y: usize) -> bool {
    if c == 0 { y <= 2 } else { y >= 6 }
}
fn must_promote(c: u8, k: u8, y: usize) -> bool {
    let (far, far2) = if c == 0 { (y == 0, y <= 1) } else { (y == 8, y >= 7) };
    match k {
        P | L => far,
        N => far2,
        _ => false,
    }
}

impl Position {
    pub fn start() -> Position {
        let mut b = [None; 81];
        let back = [L, N, S, G, K, G, S, N, L];
        for x in 0..9 {
            b[x] = Some(Piece { c: 1, k: back[x] });
            b[2 * 9 + x] = Some(Piece { c: 1, k: P });
            b[6 * 9 + x] = Some(Piece { c: 0, k: P });
            b[8 * 9 + x] = Some(Piece { c: 0, k: back[x] });
        }
        b[9 + 7] = Some(Piece { c: 1, k: B });
        b[9 + 1] = Some(Piece { c: 1, k: R });
        b[7 * 9 + 7] = Some(Piece { c: 0, k: R });
        b[7 * 9 + 1] = Some(Piece { c: 0, k: B });
        Position { b, hand: [[0; 7]; 2], turn: 0 }
    }

    /// その駒が動ける先(空きか相手の駒のあるマス)を f に渡す
    fn reach(&self, sq: usize, p: Piece, f: &mut dyn FnMut(usize)) {
        let (x, y) = ((sq % 9) as i8, (sq / 9) as i8);
        let sg = if p.c == 0 { 1 } else { -1 };
        for &(dx, dy) in steps(p.k) {
            let (nx, ny) = (x + dx, y + dy * sg);
            if (0..9).contains(&nx) && (0..9).contains(&ny) {
                let i = (ny * 9 + nx) as usize;
                if self.b[i].map_or(true, |q| q.c != p.c) {
                    f(i);
                }
            }
        }
        for &(dx, dy) in slides(p.k) {
            let (mut nx, mut ny) = (x + dx, y + dy * sg);
            while (0..9).contains(&nx) && (0..9).contains(&ny) {
                let i = (ny * 9 + nx) as usize;
                match self.b[i] {
                    None => f(i),
                    Some(q) => {
                        if q.c != p.c {
                            f(i);
                        }
                        break;
                    }
                }
                nx += dx;
                ny += dy * sg;
            }
        }
    }

    pub fn in_check(&self, c: u8) -> bool {
        let Some(ksq) = (0..81).find(|&i| self.b[i] == Some(Piece { c, k: K })) else { return false };
        let mut hit = false;
        for i in 0..81 {
            if let Some(p) = self.b[i] {
                if p.c != c && !hit {
                    self.reach(i, p, &mut |t| hit |= t == ksq);
                }
            }
        }
        hit
    }

    pub fn make(&self, m: &Move) -> Position {
        let mut n = self.clone();
        let c = self.turn;
        if m.from < 0 {
            n.hand[c as usize][m.kind as usize] -= 1;
            n.b[m.to as usize] = Some(Piece { c, k: m.kind });
        } else {
            n.b[m.from as usize] = None;
            if let Some(cap) = self.b[m.to as usize] {
                let hk = unpromoted(cap.k);
                if hk < K {
                    n.hand[c as usize][hk as usize] += 1;
                }
            }
            n.b[m.to as usize] = Some(Piece { c, k: if m.promote { promoted(m.kind) } else { m.kind } });
        }
        n.turn = 1 - c;
        n
    }

    /// 王手を放置する手や、禁じ手(二歩・行き所のない駒)を除く前の、動きだけの手
    fn pseudo(&self) -> Vec<Move> {
        let c = self.turn;
        let mut out = Vec::with_capacity(96);
        for i in 0..81 {
            let Some(p) = self.b[i] else { continue };
            if p.c != c {
                continue;
            }
            let mut tos = Vec::with_capacity(16);
            self.reach(i, p, &mut |t| tos.push(t));
            for t in tos {
                let prom_ok = can_promote_kind(p.k) && (in_zone(c, i / 9) || in_zone(c, t / 9));
                if prom_ok {
                    out.push(Move { from: i as i8, to: t as u8, kind: p.k, promote: true });
                }
                if !must_promote(c, p.k, t / 9) {
                    out.push(Move { from: i as i8, to: t as u8, kind: p.k, promote: false });
                }
            }
        }
        for k in 0..7u8 {
            if self.hand[c as usize][k as usize] == 0 {
                continue;
            }
            for t in 0..81 {
                if self.b[t].is_some() || must_promote(c, k, t / 9) {
                    continue;
                }
                if k == P && (0..9).any(|y| self.b[y * 9 + t % 9] == Some(Piece { c, k: P })) {
                    continue; // 二歩
                }
                out.push(Move { from: -1, to: t as u8, kind: k, promote: false });
            }
        }
        out
    }

    pub fn has_legal_move(&self) -> bool {
        self.pseudo().iter().any(|m| !self.make(m).in_check(self.turn))
    }

    pub fn legal_moves(&self) -> Vec<Move> {
        let c = self.turn;
        self.pseudo()
            .into_iter()
            .filter(|m| {
                let after = self.make(m);
                if after.in_check(c) {
                    return false;
                }
                // 打ち歩詰め: 歩を打って詰ませるのは反則
                !(m.from < 0 && m.kind == P && after.in_check(1 - c) && !after.has_legal_move())
            })
            .collect()
    }

    pub fn is_legal(&self, m: &Move) -> bool {
        self.legal_moves().contains(m)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn perft(p: &Position, d: u32) -> u64 {
        let ms = p.legal_moves();
        if d == 1 {
            return ms.len() as u64;
        }
        ms.iter().map(|m| perft(&p.make(m), d - 1)).sum()
    }

    #[test]
    fn perft_start() {
        let p = Position::start();
        assert_eq!(perft(&p, 1), 30);
        assert_eq!(perft(&p, 2), 900);
        assert_eq!(perft(&p, 3), 25470);
    }

    #[test]
    #[ignore] // cargo test --release -- --ignored
    fn perft_depth4_5() {
        let p = Position::start();
        assert_eq!(perft(&p, 4), 719731);
        assert_eq!(perft(&p, 5), 19861490);
    }

    fn empty() -> Position {
        Position { b: [None; 81], hand: [[0; 7]; 2], turn: 0 }
    }
    fn put(p: &mut Position, x: usize, y: usize, c: u8, k: u8) {
        p.b[y * 9 + x] = Some(Piece { c, k });
    }

    #[test]
    fn nifu_is_illegal() {
        let mut p = empty();
        put(&mut p, 4, 8, 0, K);
        put(&mut p, 4, 0, 1, K);
        put(&mut p, 2, 6, 0, P);
        p.hand[0][P as usize] = 1;
        let ms = p.legal_moves();
        assert!(!ms.iter().any(|m| m.from < 0 && m.to % 9 == 2));
        assert!(ms.iter().any(|m| m.from < 0 && m.to % 9 == 3));
    }

    #[test]
    fn uchifuzume_is_illegal() {
        // 後手玉 1一。先手の金 2三 が 1二・2二 を、角 5四 が 2一 を押さえる。1二 に歩を打つと詰む
        let mut p = empty();
        put(&mut p, 8, 0, 1, K);
        put(&mut p, 7, 2, 0, G);
        put(&mut p, 4, 3, 0, B);
        put(&mut p, 4, 8, 0, K);
        p.hand[0][P as usize] = 1;
        let ms = p.legal_moves();
        assert!(!ms.iter().any(|m| m.from < 0 && m.kind == P && m.to == 9 + 8), "1二歩打ちは打ち歩詰め");
    }

    #[test]
    fn forced_promotion() {
        let mut p = empty();
        put(&mut p, 4, 8, 0, K);
        put(&mut p, 0, 0, 1, K);
        put(&mut p, 4, 1, 0, P);
        let ms = p.legal_moves();
        let to_top: Vec<_> = ms.iter().filter(|m| m.from == 9 + 4).collect();
        assert_eq!(to_top.len(), 1);
        assert!(to_top[0].promote);
    }
}
