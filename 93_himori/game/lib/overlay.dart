// タイトル・結果(夜明け/負け)・ポーズの画面。HUD の上に重ねる。
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart' show Anchor;

import 'campaign_defs.dart';
import 'defs.dart';
import 'game.dart';
import 'hud.dart';
import 'night_defs.dart';

class ScreenOverlay {
  ScreenOverlay(this.game, this.text);
  final HimoriGame game;
  final HudText text;
  double _t = 0;

  static const _gold = Color(0xFFFFD25A);
  static const _soft = Color(0xFFCFC6A0);

  void render(Canvas c) {
    _t += 1 / 60;
    if (!game.started) {
      _title(c);
    } else if (game.won) {
      _result(c, win: true);
    } else if (game.lost) {
      _result(c, win: false);
    } else if (game.phase == Phase.morning) {
      _morning(c);
    } else if (game.halted) {
      _scrim(c, 0.5);
      text.draw(c, 'ポーズ', kViewW / 2, 66, size: 16, color: _gold, anchor: Anchor.topCenter);
      text.draw(c, 'Esc / P で つづける', kViewW / 2, 100, size: 8, anchor: Anchor.topCenter);
    }
  }

  void _scrim(Canvas c, double a) =>
      c.drawRect(const Rect.fromLTWH(0, 0, kViewW, kViewH), Paint()..color = Color.fromRGBO(5, 6, 18, a));

  bool get _blink => (_t * 2).floor().isEven;

  void _title(Canvas c) {
    _scrim(c, 0.55);
    text.draw(c, '火守', kViewW / 2, 14, size: 34, color: _gold, anchor: Anchor.topCenter);
    text.draw(c, '焚き火を まもり、5 つの夜を こえよ', kViewW / 2, 56, size: 8.5, anchor: Anchor.topCenter);
    const lines = [
      'いどう  WASD / 矢印      ダッシュ  Shift',
      '剣  J          魔法(魔法使い)  K     魔法えらび  E',
      '薪を焚き火へ  Space      交代  Q      ポーズ  Esc',
      '昼だけ: 罠を置く  F     罠えらび  G     夜にする  Enter',
    ];
    for (var i = 0; i < lines.length; i++) {
      text.draw(c, lines[i], kViewW / 2, 82 + i * 10.5, size: 6.8, color: _soft, anchor: Anchor.topCenter);
    }
    text.draw(c, '光る木の薪を拾って、火を絶やすな。火が消えるか、2 人とも倒れたら負け', kViewW / 2, 128,
        size: 6.2, color: _soft, anchor: Anchor.topCenter);
    if (_blink) text.draw(c, 'Space で はじめる', kViewW / 2, 148, size: 10, anchor: Anchor.topCenter);
  }

  void _morning(Canvas c) {
    _scrim(c, math.min(0.5, 0.5 * game.endSec / 1.2));
    if (game.endSec < 0.6) return;
    text.draw(c, '第${game.nightNo}夜を こえた', kViewW / 2, 28, size: 18, color: _gold, anchor: Anchor.topCenter);
    final rows = [
      'たおした数   ${game.nightKills}',
      '火力の最低   ${game.nightMinFire.round()}',
      'もっている薪   ${game.wood}',
      'レベル   ${game.level}',
    ];
    for (var i = 0; i < rows.length; i++) {
      text.draw(c, rows[i], kViewW / 2, 66 + i * 12, size: 8, anchor: Anchor.topCenter);
    }
    text.draw(c, '次: 第${game.nightNo + 1}夜「${kNights[game.nightNo].title}」', kViewW / 2, 120, size: 8, color: _soft, anchor: Anchor.topCenter);
    if (game.endSec > 1 && _blink) {
      text.draw(c, 'Space で 昼へ', kViewW / 2, 144, size: 10, anchor: Anchor.topCenter);
    }
  }

  void _result(Canvas c, {required bool win}) {
    _scrim(c, math.min(0.6, 0.6 * game.endSec / 1.2));
    if (game.endSec < 0.6) return;
    final head = win ? '5 つの夜を こえた!' : (game.fire.out ? '火が 消えた…' : 'みんな 倒れた…');
    text.draw(c, head, kViewW / 2, 22, size: 22, color: win ? _gold : const Color(0xFFE08070), anchor: Anchor.topCenter);
    final rows = [
      'たおした数   ${game.kills}',
      '火力の最低   ${game.minFire.round()}',
      'レベル   ${game.level}',
      if (!win) '第${game.nightNo}夜   ${(game.night.t).floor()} / ${kNightSec.round()} 秒',
    ];
    for (var i = 0; i < rows.length; i++) {
      text.draw(c, rows[i], kViewW / 2, 66 + i * 12, size: 8, anchor: Anchor.topCenter);
    }
    if (win) text.draw(c, rankOf(game.minFire, game.kills), kViewW / 2, 112, size: 11, color: _gold, anchor: Anchor.topCenter);
    if (game.endSec > 1 && _blink) {
      text.draw(c, win ? 'R で 最初の夜から' : 'R で この晩を もう一度     T で 最初から', kViewW / 2, 142,
          size: 9, anchor: Anchor.topCenter);
    }
  }
}
