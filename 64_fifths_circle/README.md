# day64 五度圏で作曲

元の記事: [音階の数学(じーくどらむす)](https://note.com/geekdrums/n/nfa5f24b40069)

五度圏の円(外=長三和音・中=短三和音・内=減三和音)で調を選ぶと、その調で使える7つのコードが隣どうしの扇形として光り、役割(T/SD/D)が色で出る。円のコードを押すと鳴って下の欄に並び、ループ再生できる。最後に置いたコード(または選んだマス)から、次に進みやすいコードを上位3つまで番号と理由つきで出す。

- 技術: Flutter (Dart)、Mac のネイティブアプリ。音は波形を自前で計算して WAV にし audioplayers で鳴らす
- 起動: `./run.sh`(= `flutter run -d macos`)
- 撮影: `./run.sh shot` → `shots/main.png`(ウィンドウを開かない)
- 確かめ: `./run.sh check`
- 調整: `lib/defs.dart`(色・候補の重み・テンポ・音色)
- 読み方: `flutter_explainer.html`
- 保留した機能(借用和音・セカンダリードミナント・転調): `proposals.md`

![](shots/main.png)
