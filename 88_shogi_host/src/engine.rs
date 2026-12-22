//! 内蔵エンジン(感想戦だけで使う、数手読みの弱いエンジン)。評価は駒の価値+少しの前進ボーナス。
//! 評価値は「手番側から見た点(歩=100)」で返す。外部の USI エンジンにはつないでいない。
use crate::shogi::*;

pub const MATE: i32 = 30000;
const INF: i32 = 100_000;
// 歩 香 桂 銀 金 角 飛 玉 と 成香 成桂 成銀 馬 龍
const VAL: [i32; 14] = [100, 430, 450, 640, 690, 890, 1040, 0, 640, 620, 630, 660, 1150, 1300];
const HAND_VAL: [i32; 7] = [105, 450, 470, 670, 720, 930, 1100];

struct Ctx {
    nodes: u64,
    limit: u64,
}

/// 手番側から見た静的評価
pub fn eval(p: &Position) -> i32 {
    let mut s = 0;
    for i in 0..81 {
        if let Some(q) = p.b[i] {
            let adv = if q.c == 0 { 8 - (i / 9) as i32 } else { (i / 9) as i32 };
            let mut v = VAL[q.k as usize];
            if matches!(q.k, P | S | N | L) {
                v += adv * 3;
            }
            s += if q.c == 0 { v } else { -v };
        }
    }
    for k in 0..7 {
        s += p.hand[0][k] as i32 * HAND_VAL[k] - p.hand[1][k] as i32 * HAND_VAL[k];
    }
    if p.turn == 0 { s } else { -s }
}

fn order(p: &Position, moves: &mut [Move]) {
    let key = |m: &Move| {
        let cap = p.b[m.to as usize].map_or(0, |q| VAL[q.k as usize]);
        cap * 8 - VAL[m.kind as usize] / 8 + if m.promote { 300 } else { 0 }
    };
    moves.sort_by_key(|m| -key(m));
}

fn qs(p: &Position, mut alpha: i32, beta: i32, qd: i32, cx: &mut Ctx) -> i32 {
    cx.nodes += 1;
    let stand = eval(p);
    if stand >= beta || qd >= 4 || cx.nodes > cx.limit {
        return stand;
    }
    alpha = alpha.max(stand);
    let mut caps: Vec<Move> = p.legal_moves().into_iter().filter(|m| p.b[m.to as usize].is_some()).collect();
    order(p, &mut caps);
    let mut best = stand;
    for m in caps {
        let sc = -qs(&p.make(&m), -beta, -alpha, qd + 1, cx);
        if sc > best {
            best = sc;
            if sc >= beta {
                break;
            }
            alpha = alpha.max(sc);
        }
    }
    best
}

fn ab(p: &Position, depth: i32, mut alpha: i32, beta: i32, ply: i32, cx: &mut Ctx) -> i32 {
    cx.nodes += 1;
    let mut moves = p.legal_moves();
    if moves.is_empty() {
        return -MATE + ply;
    }
    if depth <= 0 || cx.nodes > cx.limit {
        return qs(p, alpha, beta, 0, cx);
    }
    order(p, &mut moves);
    let mut best = -INF;
    for m in moves {
        let sc = -ab(&p.make(&m), depth - 1, -beta, -alpha, ply + 1, cx);
        if sc > best {
            best = sc;
            if sc >= beta {
                break;
            }
            alpha = alpha.max(sc);
        }
    }
    best
}

/// 局面の評価値(手番側から見た点)。詰んでいれば -MATE
pub fn score(p: &Position, depth: i32, nodes: u64) -> i32 {
    let mut cx = Ctx { nodes: 0, limit: nodes };
    ab(p, depth, -INF, INF, 0, &mut cx)
}

/// 候補手の上位 n 手と、その評価値(手番側から見た点)
pub fn candidates(p: &Position, n: usize, depth: i32, nodes: u64) -> Vec<(Move, i32)> {
    let mut cx = Ctx { nodes: 0, limit: nodes };
    let mut moves = p.legal_moves();
    order(p, &mut moves);
    let mut top: Vec<(Move, i32)> = vec![];
    for m in moves {
        let floor = if top.len() >= n { top[n - 1].1 } else { -INF };
        // 上位 n 手に入らない手は、floor 以下と分かればよいので窓を狭める
        let sc = -ab(&p.make(&m), depth - 1, -INF, -floor, 1, &mut cx);
        if sc > floor || top.len() < n {
            top.push((m, sc));
            top.sort_by_key(|t| -t.1);
            top.truncate(n);
        }
    }
    top
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn start_is_even() {
        assert_eq!(eval(&Position::start()), 0);
    }

    #[test]
    fn takes_free_rook() {
        // 先手の飛が後手の飛をただで取れる
        let mut p = Position { b: [None; 81], hand: [[0; 7]; 2], turn: 0 };
        p.b[8 * 9 + 4] = Some(Piece { c: 0, k: K });
        p.b[0 * 9 + 4] = Some(Piece { c: 1, k: K });
        p.b[4 * 9 + 0] = Some(Piece { c: 0, k: R });
        p.b[4 * 9 + 8] = Some(Piece { c: 1, k: R });
        let c = candidates(&p, 3, 2, 20_000);
        assert_eq!(c[0].0.to, (4 * 9 + 8) as u8);
        assert!(c[0].1 > 800);
    }

    #[test]
    fn speed() {
        let mut p = Position::start();
        for _ in 0..4 {
            let m = p.legal_moves()[3];
            p = p.make(&m);
        }
        let t = std::time::Instant::now();
        let s = score(&p, crate::defs::EVAL_DEPTH, crate::defs::EVAL_NODES);
        let e1 = t.elapsed();
        let t = std::time::Instant::now();
        let c = candidates(&p, 3, crate::defs::CAND_DEPTH, crate::defs::CAND_NODES);
        eprintln!("score {s} in {e1:?}, cands {} in {:?}", c.len(), t.elapsed());
    }
}
