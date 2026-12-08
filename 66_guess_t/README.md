# day66 T を当てる

ディジタル信号処理Ⅰ 第8回(LTI システム)の講義中に作った問題集。入力と出力の例から規則 T を推理し、x₂ の出力を棒グラフで描いて当てる(10問。第1幕 LTI と分かっている／第2幕 中身は分からない＋線形・時不変の○×)。

- 技術: 素の JS + HTML(1枚)
- 起動: `open index.html`
- 操作: ←→ で時刻 n を選び、↑↓ で値を1ずつ。押すたびに硬い手ごたえ(手ごたえの4案くらべは `mockups.html`、採用は D)
- 記録: 解いた問題は localStorage(`dsp-t-ateru-v1`)に自動保存。最初のステージ選択画面から続きを選べる

## ファイルの置き場所

本体は講義フォルダにあり、ここにはシンボリックリンクを置いている(講義の資料としても使うため。改名で壊れないよう、実体は動かさない)。

- `index.html` → [[60_courses/digital_signal/2026-12-08_Tを当てる.html|60_courses/digital_signal/2026-12-08_Tを当てる.html]]
- `mockups.html` → [[60_courses/digital_signal/2026-12-08_手ごたえ比較.html|60_courses/digital_signal/2026-12-08_手ごたえ比較.html]]
- 問題は本体の `const Q`、続きの案は `60_courses/digital_signal/proposals.md`(「T を当てる」の続き)
