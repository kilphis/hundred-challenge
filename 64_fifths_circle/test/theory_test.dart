import 'package:flutter_test/flutter_test.dart';
import 'package:fifths_circle/theory.dart';

void main() {
  test('C長調の7つ', () {
    const k = MusicKey(0, false);
    expect(k.diatonic.map((c) => '${c.name}:${k.roman(c)}:${k.function(c)}').toSet(),
        {'F:IV:SD', 'C:I:T', 'G:V:D', 'Dm:ii:SD', 'Am:vi:T', 'Em:iii:T', 'B°:vii°:D'});
  });
  test('根音', () {
    for (var p = 0; p < 12; p++) {
      expect(majorNames[p].startsWith(['C','D♭','D','E♭','E','F','F♯','G','A♭','A','B♭','B'][Chord(Ring.major, p).root]), true);
    }
  });
  test('G の次は C、Dm の次は G', () {
    const k = MusicKey(0, false);
    expect(candidates(k, const Chord(Ring.major, 1)).first.chord.name, 'C');
    expect(candidates(k, const Chord(Ring.minor, 11)).first.chord.name, 'G');
  });
  test('A短調', () {
    const k = MusicKey(0, true);
    expect(k.roman(const Chord(Ring.minor, 0)), 'i');
    expect(k.roman(const Chord(Ring.major, 1)), 'VII');
  });
}
