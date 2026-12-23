// 待機スロットを出す場所の規則(純関数。DOM に依らないので node でテストできる)。使うのは screens/idle_slot.js。
/**
 * 待機スロットを出す場所。出さないなら null。
 * @param {{ phase: string, mode?: string, role?: string, myMatch?: {paused?: boolean}|null }} q
 *   phase = st.phase("lobby"|"running"|"finished") / mode = board.js の mode()("bracket"|"match"|"watch"|"result")
 *   role = st.you.role / myMatch = 自分が出ている進行中の試合(無ければ null)
 */
export function idleWhere({ phase, mode, role, myMatch = null }) {
  if (phase === "finished") return null;
  if (phase === "lobby") return "lobby";
  if (mode === "match") return myMatch?.paused ? "paused" : null; // 相手の接続待ちの間だけ
  if (mode === "bracket") return role === "player" ? "bracket" : null; // 勝ち抜け待機(試合が無い間)
  return null; // watch(観戦中)・result・敗退者
}
