// 調整で変わる数値・色・文言はここに集める。
import 'package:material_ui/material_ui.dart';

// ---- 見た目 ----
const bg = Color(0xFF14161C);
const panelBg = Color(0xFF1C1F27);
const ink = Color(0xFFE8E6E1);
const inkDim = Color(0xFF8A8D96);
const cellBase = Color(0xFF262A34); // 調の外のマス
const cellLine = Color(0xFF3A3F4B);

// 役割の色(T=落ち着く, SD=広がる, D=戻りたくなる)
const funcColor = {
  'T': Color(0xFF4F8FD6),
  'SD': Color(0xFF5DB37E),
  'D': Color(0xFFE0874A),
};
const funcName = {
  'T': 'トニック(落ち着く)',
  'SD': 'サブドミナント(広がる)',
  'D': 'ドミナント(戻りたくなる)',
};

// 円の輪の内径・外径(半径に対する比)。0=外(長調) 1=中(短調) 2=内(減三和音)
const ringRadii = [
  [0.70, 1.00],
  [0.46, 0.70],
  [0.25, 0.46],
];
const ringNames = ['外: 長三和音', '中: 短三和音', '内: 減三和音'];

// ---- 次のコードの候補の重み ----
const wFifthDown = 1.0; // 反時計回りに1つ(根音が5度下がる。いちばん強い流れ)
const wFifthUp = 0.45; // 時計回りに1つ
const wStep = 0.25; // 根音が隣の音(2度)へ
const wCommon = 0.3; // 共通の音1つあたり
const wResolve = 0.6; // ドミナントからトニックへ戻る
// 役割の流れ [いま][次]。T→SD→D→T を基本に。
const wFlow = {
  'T': {'T': 0.1, 'SD': 0.6, 'D': 0.4},
  'SD': {'T': 0.3, 'SD': 0.2, 'D': 0.9},
  'D': {'T': 0.8, 'SD': 0.0, 'D': 0.1},
};
const wDim = -0.4; // 減三和音は初めは使いにくいので控えめに
const topN = 3; // 番号を付けて見せる数

// ---- 進行 ----
const maxSlots = 16;
const tempoDefault = 90.0;
const tempoMin = 50.0;
const tempoMax = 160.0;
const beatsPerChord = 4;

// ---- 音 ----
const sampleRate = 44100;
const chordPreviewSec = 1.4;
const harmonics = [1.0, 0.45, 0.22, 0.10, 0.05]; // 倍音の強さ(柔らかいエレピ寄り)
const decayPerSec = 1.8; // 打鍵後の減衰の速さ
const attackSec = 0.008;
const releaseSec = 0.06;
const strikesPerChord = 2; // 1小節の中で何回弾き直すか
const bassGain = 0.9;
const upperGain = 0.5;
const bassLow = 36; // ベースの音域(MIDI) C2〜
const upperLow = 55; // 和音の音域(MIDI) G3〜F#4
