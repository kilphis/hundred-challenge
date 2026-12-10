# 紙(IMG_0570.JPG)の Node / Hub / Machine。音は鳴らさず、Machine に渡された 再生 を呼ぶだけ
class Node:
    def __init__(self, line, repeat=1, name="", tune="verse"):
        self.line = line
        self.repeat = repeat
        self.hub = None
        self.name = name  # 図に出す番号(紙の丸数字)。紙には無い
        self.tune = tune  # どの節で歌うか(TUNES / VOCALS の名前)。紙には無い

    def sing(self, k, 歌い手=1, 再生=None):
        # 直し4: 紙は repeat 回まとめて歌うが、行の区切りで割り込めるよう1行ずつ歌う
        if 再生 is not None:
            再生(self.tune, k, 歌い手)  # 紙では print(self.line)
        return self.line

    def go(self):
        return self.hub

class Hub(Node):
    def __init__(self, line, chorus, verses, name=""):
        super().__init__(line, name=name, tune="hub")
        self.chorus = chorus
        self.verses = verses
        self.switch = True  # 直し1: 紙では「:」で省略。無いと最初の go で AttributeError
        self._left = iter(verses)  # 直し2: next() はリストに使えない(TypeError)。iter を通す

    def go(self):
        if self.switch:
            self.switch = False
            return self.chorus
        self.switch = True
        return next(self._left, None)

class DiceHub(Hub):
    # 紙の Hub の switch(交互)を、重みつきのサイコロに替えたもの。紙には無い
    def __init__(self, line, chorus, verses, weights, rng=None, name=""):
        super().__init__(line, chorus, verses, name=name)
        self.weights = weights  # {行き先の番号: 重み}
        self.rng = rng

    def odds(self):
        # 行き先の番号 → 確率。図の太さと数字にも使う
        total = sum(self.weights.values())
        return {k: w / total for k, w in self.weights.items() if w > 0}

    def go(self):
        odds = self.odds()
        pick = self.rng.choices(list(odds), weights=list(odds.values()))[0]
        by = {n.name: n for n in (self.chorus, *self.verses)}
        return by.get(pick)  # "終" は None = 歌い終わり

class Machine:
    # 紙の Machine に「時計」と「出来事の台本」を足したもの。
    # 横の出来事は予約に入り、区切り(節 = hub の終わり / 行 = 各行の終わり)で実行される
    def __init__(self, start, 台本=(), 出来事=None, 区切り="節", 長さ=None, 上限=40, 再生=None,
                 天気=0, 天気_上限=3, 応え=("chorus", "hub"), 窓=0.15, 声_上限=5):
        self.current = start
        # 縦の軸は2つ: 天気(楽団の楽器の数)と、作業(作業中だけ船員が歌う。声の数 = 歌い手)
        self.天気, self.天気_上限 = 天気, 天気_上限
        self.作業 = None  # None / "綱" / "甲板"
        self.作業傾き = {}  # 作業の種類で傾くサイコロの重み(横の出来事の傾きとは別に掛け合わせる)
        self.応え, self.窓, self.声_上限 = 応え, 窓, 声_上限
        self.k = 0  # いまの状態の何回目か
        self.歩 = 0  # 状態を訪れた回数(0 から)
        self.t = 0.0
        self.歌い手 = 1
        self.区切り = 区切り
        self.出来事 = 出来事 or {}
        self.長さ = 長さ  # (tune, k) → 1行の秒数
        self.再生 = 再生  # (tune, k, 歌い手) → 音を録る
        self.上限 = 上限
        self.nodes = {}
        todo = [start]
        while todo:
            n = todo.pop()
            if n is None or n.name in self.nodes:
                continue
            self.nodes[n.name] = n
            todo += [n.chorus, *n.verses] if isinstance(n, Hub) else [n.hub]
        self.hub = next(n for n in self.nodes.values() if isinstance(n, Hub))
        self.台本 = sorted(台本, key=lambda e: e[1])
        self.予約 = None
        self.締め = None  # 到着で向かった行。歌い終えたら hub で終わる
        self.終わる = False
        self.傾き = {}  # サイコロの hub にいま効いている傾き
        self.cut = False
        self.log = []  # 歌った行
        self.記録 = []  # 出来事の命令と実行

    def _場(self):
        # 音を作るのに要る縦の様子(録音.再生 に渡す)
        return dict(声=self.歌い手, 天気=self.天気, 作業=self.作業)

    def _拍(self, n, t0, te):
        # 「引く」の判定: 綱を引く作業中、応えの行の頭から 窓 秒以内なら揃った
        if self.作業 != "綱":
            return "綱を引いていない(数えない)"
        ずれ = te - t0
        if n.tune in self.応え and abs(ずれ) <= self.窓:
            self.歌い手 = min(self.声_上限, self.歌い手 + 1)
            return f"揃った(ずれ {ずれ:+.2f}秒)→ 声 {self.歌い手}"
        self.歌い手 = max(1, self.歌い手 - 1)
        return f"外れた({'呼びかけの行' if n.tune not in self.応え else f'ずれ {ずれ:+.2f}秒'})→ 声 {self.歌い手}"

    def _受ける(self, n, t0, t1):
        # この行の間 [t0, t1) に来た出来事を受け取る。縦(人・天気・作業)はその場で、横は予約に、拍は判定。
        # 次の行の頭のすぐ手前で押した「引く」は、次の行の頭に向けたものなので残しておく
        変わる, 残す = [], []
        for 名前, te in self.台本:
            d = self.出来事[名前]
            if te >= t1 or (d["軸"] == "拍" and te >= t1 - self.窓):
                残す.append((名前, te))
                continue
            e = dict(名前=名前, 軸=d["軸"], 命令=te, 実行=None, 待ち=None, 結果="", 行き先=d.get("行き先"), 元=None, 着=None, 消えた=None)
            self.記録.append(e)
            if d["軸"] != "横":
                e.update(実行=te, 待ち=0.0)
                変わる.append(max(0.0, te - t0))
            if "天気" in d or d["軸"] == "天気":
                self.天気 = d["天気"] if "天気" in d else min(self.天気_上限, max(0, self.天気 + d["量"]))
                if d["軸"] == "天気":
                    e["結果"] = f"天気 {self.天気} 段に(その場で)"
            if d["軸"] == "拍":
                e["結果"] = self._拍(n, t0, te)
            elif d["軸"] == "作業":
                self.作業, self.作業傾き = d["作業"], d.get("傾き", {})
                e["結果"] = f"作業 {self.作業}(歌う)" if self.作業 else "作業おわり(歌が止む)"
            elif d["軸"] == "縦":
                self.歌い手 = min(self.声_上限, self.歌い手 + 1)
                e["結果"] = f"人手 {self.歌い手} 人に(その場で)"
            elif d["軸"] == "横":
                if "天気" in d:
                    変わる.append(max(0.0, te - t0))
                if self.予約 is not None:
                    self.予約.update(結果=f"{名前} に上書きされた", 消えた=te)
                e["結果"] = "予約中"
                self.予約 = e
        self.台本 = 残す
        return 変わる

    def _命令(self, now, t):
        # 予約の行き先へ移す(紙で節を待つとき・行で待つとき)。移らなかったら None
        e, self.予約 = self.予約, None
        to = self.nodes[e["行き先"]]
        e.update(実行=round(t, 2), 待ち=t - e["命令"], 元=now.name)
        if to is now:
            e["結果"] = "もうその行にいる(そのまま続ける)"
            return None
        e.update(着=to.name, 結果=f"{now.name} → {to.name} に移った")
        self.hub.switch = to is not self.hub.chorus  # サビへ跳んだら次は替え詞、替え詞へ跳んだら次はサビ(紙の hub)
        self.終わる = False
        self.締め = to if self.出来事[e["名前"]].get("終わる") else None
        return to

    def _振る(self):
        # サイコロの hub を、いま効いている傾きで振る。戻り値は (行き先, 確率の表)
        base = self.hub.weights
        self.hub.weights = {k: v * self.傾き.get(k, 1) * self.作業傾き.get(k, 1) for k, v in base.items()}
        p = self.hub.odds()
        to = self.hub.go()
        self.hub.weights = base
        return to, p

    def _傾けて振る(self, t):
        # サイコロの hub で節を待つとき: 行き先は命令せず、重みを傾けて振る。
        # 傾きは次の横の出来事が来るまで効き続ける(嵐も到着が近いのも、続く状態なので)
        e, self.予約 = self.予約, None
        self.傾き = self.出来事[e["名前"]]["傾き"]
        to, p = self._振る()
        got = to.name if to else "終"
        当たり = "当たり" if got in self.傾き else "外れ"
        e.update(実行=round(t, 2), 待ち=t - e["命令"], 元=self.hub.name, 着=got,
                 結果=f"サイコロ → {got}({当たり}。傾けた " + "・".join(f"{k} {p[k]:.0%}" for k in self.傾き) + "。以後も傾いたまま)")
        return to

    def _おしまい(self, why):
        if self.予約 is not None:
            self.予約["結果"] = why
        for 名前, te in self.台本:
            self.記録.append(dict(名前=名前, 軸=self.出来事[名前]["軸"], 命令=te, 実行=None, 待ち=None, 結果="曲が終わったあと", 行き先=None, 元=None, 着=None, 消えた=None))
        return False

    def step(self):
        n, t0 = self.current, self.t
        t1 = t0 + self.長さ(n.tune, self.k)
        前 = self._場()
        変わる = self._受ける(n, t0, t1)
        後 = self._場()
        声 = 前 if not 変わる or 前 == 後 else (前, 後, min(変わる))  # 行の途中で縦が変わったら、そこから混ぜ替える
        self.log.append(dict(状態=n.name, k=self.k, 歩=self.歩, 行=n.sing(self.k, 声, self.再生), 始=round(t0, 3), 終=round(t1, 3),
                             歌い手=self.歌い手, 天気=self.天気, 作業=self.作業, 前=前))
        self.t = t1
        最後 = self.k + 1 >= n.repeat
        nxt = False  # False = まだ決まっていない
        if self.予約 is not None and self.区切り == "行":
            nxt = self._命令(n, t1) or False
        if nxt is False and not 最後:
            self.k += 1
            return True
        if nxt is False:
            if n is self.締め:
                self.終わる = True
            if n is self.hub and self.予約 is not None:
                nxt = self._傾けて振る(t1) if isinstance(n, DiceHub) else self._命令(n, t1)
            elif n is self.hub and self.終わる:
                nxt = None
            elif isinstance(n, DiceHub):
                nxt = self._振る()[0]
            else:
                nxt = n.go()
        self.current, self.k = nxt, 0
        self.歩 += 1
        if self.current is None:
            return self._おしまい("区切りの前に曲が終わった")
        if self.歩 >= self.上限:
            self.cut = True
            return self._おしまい("上限で打ち切り")
        return True


def make_song(weights=None, rng=None):
    # weights が None なら紙どおり(交互)、あればサイコロの hub
    n1 = Node("What will we do with a drunken sailor?", repeat=3, name="1", tune="sailor")  # 歌声
    n3 = Node("Way hay and up she rises", repeat=3, name="3", tune="chorus")  # 歌声
    n4 = Node("That's what we do with a drunken sailor", repeat=3, name="4", tune="thats")  # 歌声
    n5 = Node("Shave his belly with a rusty razor", repeat=3, name="5", tune="shave")  # 歌声
    n6 = Node("Put him in a long boat till he's sober", repeat=3, name="6", tune="longboat")  # 歌声
    if weights is None:
        hub = Hub("Early in the morning", chorus=n3, verses=[n5, n6, n4], name="2")
    else:
        hub = DiceHub("Early in the morning", chorus=n3, verses=[n5, n6, n4], weights=weights, rng=rng, name="2")
    for n in (n1, n3, n4, n5, n6):
        n.hub = hub
    return n1


def nodes_from(start):
    # start から go の行き先をたどって、全部の状態を集める(図はコードから作る)
    seen, todo = [], [start]
    while todo:
        n = todo.pop(0)
        if n is None or n in seen:
            continue
        seen.append(n)
        if isinstance(n, Hub):
            todo += [n.chorus, *n.verses]
        else:
            todo.append(n.hub)
    return seen
