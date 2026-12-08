// 五度圏の音楽理論(画面と音から独立した、純粋な計算だけ)。
// 音の番号は C=0, C#=1, ... B=11。五度圏の位置 p(0=上の C、時計回り)の
// 長調の根音は 7p mod 12(7 と 12 が互いに素なので12個すべてを1回ずつ通る)。
import 'defs.dart';

const majorNames = ['C', 'G', 'D', 'A', 'E', 'B', 'F♯', 'D♭', 'A♭', 'E♭', 'B♭', 'F'];
const minorNames = ['Am', 'Em', 'Bm', 'F♯m', 'C♯m', 'G♯m', 'E♭m', 'B♭m', 'Fm', 'Cm', 'Gm', 'Dm'];
const dimNames = ['B°', 'F♯°', 'C♯°', 'G♯°', 'D♯°', 'A♯°', 'F°', 'C°', 'G°', 'D°', 'A°', 'E°'];

enum Ring { major, minor, dim }

int mod12(int x) => ((x % 12) + 12) % 12;

class Chord {
  final Ring ring;
  final int pos; // 五度圏の位置 0..11
  const Chord(this.ring, this.pos);

  int get root => switch (ring) {
        Ring.major => mod12(7 * pos),
        Ring.minor => mod12(7 * pos + 9), // 平行短調 = 長調の短3度下
        Ring.dim => mod12(7 * pos + 11), // その長調の7番目の音
      };
  List<int> get intervals => switch (ring) {
        Ring.major => const [0, 4, 7],
        Ring.minor => const [0, 3, 7],
        Ring.dim => const [0, 3, 6],
      };
  Set<int> get pitchClasses => {for (final i in intervals) mod12(root + i)};
  String get name => switch (ring) {
        Ring.major => majorNames[pos],
        Ring.minor => minorNames[pos],
        Ring.dim => dimNames[pos],
      };

  @override
  bool operator ==(Object other) => other is Chord && other.ring == ring && other.pos == pos;
  @override
  int get hashCode => ring.index * 12 + pos;
}

/// 調。pos は平行長調の五度圏の位置(C長調とA短調はどちらも 0)。
class MusicKey {
  final int pos;
  final bool minor;
  const MusicKey(this.pos, this.minor);

  Chord get tonic => Chord(minor ? Ring.minor : Ring.major, pos);
  String get name => minor ? '${minorNames[pos]} (短調)' : '${majorNames[pos]} (長調)';

  /// 円の上で隣どうしの3列ぶん(長3つ・短3つ)と、真ん中の減三和音1つ。
  bool isDiatonic(Chord c) {
    final d = mod12(c.pos - pos);
    if (c.ring == Ring.dim) return d == 0;
    return d == 0 || d == 1 || d == 11;
  }

  List<Chord> get diatonic => [
        for (final r in [Ring.major, Ring.minor])
          for (final d in [11, 0, 1]) Chord(r, mod12(pos + d)),
        Chord(Ring.dim, pos),
      ];

  static const _romanMajor = {0: 'I', 2: 'ii', 4: 'iii', 5: 'IV', 7: 'V', 9: 'vi', 11: 'vii°'};
  static const _romanMinor = {0: 'i', 2: 'ii°', 3: 'III', 5: 'iv', 7: 'v', 8: 'VI', 10: 'VII'};
  static const _funcMajor = {'I': 'T', 'iii': 'T', 'vi': 'T', 'ii': 'SD', 'IV': 'SD', 'V': 'D', 'vii°': 'D'};
  static const _funcMinor = {'i': 'T', 'III': 'T', 'ii°': 'SD', 'iv': 'SD', 'VI': 'SD', 'v': 'D', 'VII': 'D'};

  /// 度数(ローマ数字)。調の外なら null。
  String? roman(Chord c) {
    if (!isDiatonic(c)) return null;
    final iv = mod12(c.root - tonic.root);
    return (minor ? _romanMinor : _romanMajor)[iv];
  }

  /// 役割 'T' / 'SD' / 'D'。調の外なら null。
  String? function(Chord c) {
    final r = roman(c);
    if (r == null) return null;
    return (minor ? _funcMinor : _funcMajor)[r];
  }
}

class Candidate {
  final Chord chord;
  final double score; // 0..1(いちばん良いものが 1)
  final List<String> reasons;
  Candidate(this.chord, this.score, this.reasons);
}

/// いまのコード cur から、調の中のどのコードへ進みやすいか。
List<Candidate> candidates(MusicKey key, Chord cur) {
  final fc = key.function(cur);
  final raw = <Candidate>[];
  for (final n in key.diatonic) {
    if (n == cur) continue;
    var s = 0.0;
    final why = <String>[];
    final d = mod12(n.root - cur.root);
    if (d == 5) {
      s += wFifthDown;
      why.add('反時計回り(根音が5度下へ)');
    } else if (d == 7) {
      s += wFifthUp;
      why.add('時計回り(根音が5度上へ)');
    } else if (d == 2 || d == 10) {
      s += wStep;
      why.add('根音が隣の音へ');
    }
    final ct = cur.pitchClasses.intersection(n.pitchClasses).length;
    if (ct > 0) {
      s += wCommon * ct;
      why.add('共通音×$ct');
    }
    final fn = key.function(n);
    if (fc != null && fn != null) {
      final f = wFlow[fc]![fn]!;
      s += f;
      if (f >= 0.5) why.add('$fc→$fn');
      if (fc == 'D' && n == key.tonic) {
        s += wResolve;
        why.add('主和音に解決');
      }
    }
    if (n.ring == Ring.dim) s += wDim;
    raw.add(Candidate(n, s, why));
  }
  final mx = raw.fold<double>(0.0001, (m, c) => c.score > m ? c.score : m);
  final out = [for (final c in raw) Candidate(c.chord, c.score / mx, c.reasons)];
  out.sort((a, b) => b.score.compareTo(a.score));
  return out;
}

/// 鳴らす音(MIDI 番号)。ベースに根音、上に和音を狭い音域で。
List<int> voicing(Chord c) {
  final notes = <int>[bassLow + c.root];
  for (final pc in c.pitchClasses) {
    notes.add(upperLow + mod12(pc - mod12(upperLow)));
  }
  return notes;
}
