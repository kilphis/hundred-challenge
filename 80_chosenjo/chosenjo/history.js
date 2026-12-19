/* 取り消し・やり直しの履歴。状態を文字列(JSON)のまま積む。上限を超えたら古いほうから捨てる。
   History.make(上限) → { reset(j), push(j), undo(), redo(), canUndo(), canRedo() }
   push は直前と同じ中身なら積まず false を返す。undo/redo は戻した先の文字列(できなければ null)。 */
const History = {
  make(limit = 100) {
    let a = [], i = -1;
    return {
      reset(j) { a = [j]; i = 0; },
      push(j) {
        if (a[i] === j) return false;
        a.length = i + 1; a.push(j);
        if (a.length > limit) a.shift();
        i = a.length - 1; return true;
      },
      undo() { return i > 0 ? a[--i] : null; },
      redo() { return i < a.length - 1 ? a[++i] : null; },
      canUndo: () => i > 0, canRedo: () => i < a.length - 1,
      size: () => a.length,
    };
  },
};
