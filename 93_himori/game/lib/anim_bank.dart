// 絵(横一列の PNG + JSON)を読んで SpriteAnimation にする。読み込みは 1 度だけ(キャッシュ)。
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'defs.dart';

const String kSpriteDir = 'assets/sprites/';
const String kFxDir = 'assets/fx/';

/// 1 つの動き(例: hero_walk_s)。
class AnimClip {
  AnimClip(this.animation, this.w, this.h, this.anchorX, this.anchorY, this.frames);
  final SpriteAnimation animation;
  final double w, h;
  /// 絵の左上から見た「足元の点」(px)。ここを位置に合わせて描く。
  final double anchorX, anchorY;
  final int frames;
}

class AnimBank {
  AnimBank._();
  static final Map<String, AnimClip?> _cache = {};

  /// `<dir><key>.png/.json` を読む。無ければ null(キャッシュする)。
  static Future<AnimClip?> load(String key, {String dir = kSpriteDir}) async {
    final full = '$dir$key';
    if (_cache.containsKey(full)) return _cache[full];
    AnimClip? clip;
    try {
      final meta = jsonDecode(await rootBundle.loadString('$full.json')) as Map<String, dynamic>;
      final ui.Image image = await Flame.images.load('$full.png');
      clip = fromMeta(image, meta);
    } catch (_) {
      clip = null;
    }
    _cache[full] = clip;
    return clip;
  }

  static AnimClip fromMeta(ui.Image image, Map<String, dynamic> meta) {
    final w = (meta['frame_w'] as num).toDouble(), h = (meta['frame_h'] as num).toDouble();
    final n = (meta['frames'] as num).toInt();
    final fps = (meta['fps'] as num).toDouble();
    final loop = (meta['loop'] as bool?) ?? true;
    final durs = (meta['durations_ms'] as List?)?.map((e) => (e as num) / 1000.0).toList();
    final sprites = [
      for (var i = 0; i < n; i++)
        Sprite(image, srcPosition: Vector2(i * w, 0), srcSize: Vector2(w, h)),
    ];
    final steps = durs ?? List<double>.filled(n, 1 / fps);
    final anim = SpriteAnimation.variableSpriteList(sprites, stepTimes: steps, loop: loop);
    // 足元の点: 狼(斜め視点)は JSON の origin、それ以外は 横中央・下から 3 マス上。
    final ax = (meta['origin_x'] as num?)?.toDouble() ?? w / 2;
    final ay = (meta['origin_y'] as num?)?.toDouble() ?? (h - kFootFromBottom);
    return AnimClip(anim, w, h, ax, ay, n);
  }

  /// 同期で取り出す(preload 済みのものだけ)。
  static AnimClip? peek(String key, {String dir = kSpriteDir}) => _cache['$dir$key'];

  /// 1 体ぶんの全部の動きを先に読む。
  static Future<void> preload(ActorDef d) async {
    for (final k in fileKeys(d)) {
      await load(k);
    }
  }

  /// その体が使い得るファイル名の一覧。
  static List<String> fileKeys(ActorDef d) {
    final dirs = switch (d.dirMode) {
      DirMode.human => const ['', '_b', '_s'],
      DirMode.side => const [''],
      DirMode.wolf5 => const ['_e', '_ne', '_n', '_se', '_s'],
    };
    final names = <String>{for (final s in AState.values) d.animName(s)};
    return [for (final n in names) for (final x in dirs) '${d.file}_$n$x'];
  }
}
