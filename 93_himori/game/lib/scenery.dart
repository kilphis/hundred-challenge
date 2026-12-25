// 背景(ステージの地面)。基本は A「森の縁」= assets/sprites/bg_forest_edge.*(tools/gen_bg_forest.py が焼く)。
// B 深い森・C 草むら・D 苔と根の林床は、同じ形式の絵+json を足して [stage] の名前で切り替える(未着手)。
import 'dart:convert';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'anim_bank.dart';

const String kStageDefault = 'bg_forest_edge';

/// 茂みなど「足元の y で前後が決まる」置物。solid は人が通れない円(世界座標の足元からの差)。
class PropDef {
  PropDef(this.img, this.ox, this.oy, this.footY, this.solid);
  final String img;
  final double ox, oy, footY;
  final List<(Vector2, double)> solid;
}

class StageData {
  StageData(this.name, this.walkTop, this.props, this.woodSpots);
  final String name;
  final double walkTop;
  final List<PropDef> props;
  final List<Vector2> woodSpots;

  static Future<StageData> load(String name) async {
    final j = jsonDecode(await rootBundle.loadString('$kSpriteDir$name.json')) as Map<String, dynamic>;
    final props = <PropDef>[];
    for (final p in j['props'] as List) {
      final x = (p['x'] as num).toDouble(), y = (p['y'] as num).toDouble();
      props.add(PropDef(
        p['img'] as String,
        (p['ox'] as num).toDouble(),
        (p['oy'] as num).toDouble(),
        y,
        [
          for (final s in p['solid'] as List)
            (Vector2(x + (s['dx'] as num).toDouble(), y + (s['dy'] as num).toDouble()), (s['r'] as num).toDouble())
        ],
      ));
    }
    return StageData(
      name,
      (j['walk_top'] as num).toDouble(),
      props,
      [for (final w in j['wood_spots'] as List) Vector2((w[0] as num).toDouble(), (w[1] as num).toDouble())],
    );
  }
}

/// 地面(1 枚の絵)。いちばん奥に敷く。
class Ground extends PositionComponent {
  Ground(this.stage) : super(position: Vector2.zero()) {
    priority = -100000;
  }
  final StageData stage;
  Image? _img;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  @override
  Future<void> onLoad() async {
    _img = await Flame.images.load('$kSpriteDir${stage.name}.png');
    size = Vector2(_img!.width.toDouble(), _img!.height.toDouble());
  }

  @override
  void render(Canvas canvas) {
    final i = _img;
    if (i != null) canvas.drawImage(i, Offset.zero, _paint);
  }
}

/// 茂み。人・モンスターと同じく足元 y で前後に並ぶ。
class Prop extends PositionComponent {
  Prop(this.def) : super(position: Vector2(def.ox, def.oy)) {
    priority = def.footY.round();
  }
  final PropDef def;
  Image? _img;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  @override
  Future<void> onLoad() async {
    _img = await Flame.images.load('$kSpriteDir${def.img}.png');
  }

  @override
  void render(Canvas canvas) {
    final i = _img;
    if (i != null) canvas.drawImage(i, Offset.zero, _paint);
  }
}
