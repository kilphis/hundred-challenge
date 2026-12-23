// 他の試合の音を鳴らすかどうかの規則(純関数。画面に依らないので node でテストできる)。
//  - 自分の試合の音 → 鳴らす
//  - 自分が試合に出ている最中(別の試合の音) → 鳴らさない
//  - 試合に出ていない人(敗退・観戦者・勝ち抜け待機・ホスト・大画面) → いま画面に出している試合だけ鳴らす
// ラウンド開始・勝ち上がり・優勝・入室など、試合に属さない共通音はこの関数を通さず、全員に鳴る。
/**
 * @param {{ target: string, mine: boolean, inMatch: boolean, viewing: string|null }} q
 *   target  音の元の試合 id / mine  それが自分の試合か / inMatch  自分がいま試合に出ているか
 *   viewing  いま画面に出している試合 id(観戦ペインで選んでいる試合。無ければ null)
 */
export function audible({ target, mine, inMatch, viewing }) {
  if (mine) return true;
  if (inMatch) return false;
  return viewing != null && viewing === target;
}

/** 自分(pid)がいま進行中の試合に出ているか */
export function isInMatch(matches, pid) {
  return !!pid && (matches ?? []).some((m) => m.state === "playing" && (m.a?.pid === pid || m.b?.pid === pid));
}
