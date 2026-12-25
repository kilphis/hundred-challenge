// 絵のある動く体の土台。状態(待機・移動・攻撃・被弾・倒れる)・向き・足元の影・当たりのコマ。
// 位置 = 足元の点。接地線は絵の下から 3 マス上(anim_bank が anchor に変換)。
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import 'anim_bank.dart';
import 'defs.dart';

class Actor extends PositionComponent {
  Actor(this.def, {Vector2? at}) : super(position: at, anchor: Anchor.topLeft, size: Vector2.zero());

  final ActorDef def;
  late int maxHp = def.hp;
  late int hp = def.hp;

  /// 向き(単位ベクトル)。
  Vector2 facing = Vector2(1, 0);
  AState state = AState.idle;
  double invuln = 0;
  double stun = 0;
  /// 経過(点滅などに使う)。
  double clock = 0;
  /// 体を色で染める強さ 0〜1(大技の溜め・後隙)。
  double glow = 0;
  Color glowColor = const Color(0xFFFF9A3C);

  SpriteAnimationTicker? _ticker;
  AnimClip? _clip;
  String _key = '';
  bool _flip = false;
  AState _shown = AState.idle;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;
  final Paint _shadow = Paint()..color = const Color(0x59000000);

  /// 被弾後の無敵の長さ。
  double get invulnSec => kInvulnSec;
  bool get alive => hp > 0;
  bool get dying => state == AState.die;
  AnimClip? get clip => _clip;
  double get bodyR => def.bodyR;
  /// 見た目の高さ(浮いている分)。
  double get lift => def.flying ? def.flyHeight : 0;
  /// 体の中心(当たり判定・狙う点)。足元から体の半分だけ上。
  Vector2 get bodyPos => position + Vector2(0, -(_clip?.h ?? 20) * 0.35 - lift);

  /// 現在の動きが「1 回で終わる」種類か。
  static bool isOnce(AState s) =>
      s == AState.attack || s == AState.hurt || s == AState.die || s == AState.cast || s == AState.howl;

  /// 状態を変える。同じ状態なら何もしない(force で最初から)。
  void setState(AState s, {bool force = false}) {
    if (state == s && !force) return;
    if (state == AState.die && !force) return;
    state = s;
    _rebuild(restart: true);
  }

  /// 向きを変える(ゼロベクトルは無視)。
  void face(Vector2 v) {
    if (v.length2 < 1e-6) return;
    facing = v.normalized();
  }

  // ---- 絵の選択 ----
  String _suffix() {
    final f = facing;
    switch (def.dirMode) {
      case DirMode.side:
        return '';
      case DirMode.human:
        if (f.y.abs() > f.x.abs() * 1.2) return f.y < 0 ? '_b' : '';
        return '_s';
      case DirMode.wolf5:
        // 画面の角度(上向きが +)を、真上 90° 〜 真下 -90° の 5 方向に丸める。
        final deg = math.atan2(-f.y, f.x.abs()) * 180 / math.pi;
        final i = ((deg + 90) / 45).round().clamp(0, 4);
        return const ['_s', '_se', '_e', '_ne', '_n'][i];
    }
  }

  bool _wantFlip() => switch (def.dirMode) {
        DirMode.human => _suffix() == '_s' && facing.x < 0,
        _ => facing.x < -0.01,
      };

  AnimClip? _find(AState s, String suffix) {
    // 無ければ: cast → attack、run → move、最後は待機。
    final order = <AState>[s, if (s == AState.cast) AState.attack, if (s == AState.run) AState.move, AState.idle];
    for (final t in order) {
      final c = AnimBank.peek('${def.file}_${def.animName(t)}$suffix');
      if (c != null) {
        _shown = t;
        return c;
      }
    }
    return null;
  }

  void _rebuild({bool restart = false}) {
    final suffix = _suffix();
    final key = '${state.name}$suffix';
    _flip = _wantFlip();
    if (!restart && key == _key) return;
    final keepIndex = (!restart && _ticker != null) ? _ticker!.currentIndex : 0;
    final c = _find(state, suffix);
    _key = key;
    if (c == null) {
      _clip = null;
      _ticker = null;
      return;
    }
    _clip = c;
    final a = c.animation.clone()..loop = !isOnce(state);
    final t = a.createTicker();
    t.currentIndex = math.min(keepIndex, c.frames - 1);
    final hit = def.hitFrame[state];
    t.onFrame = (i) {
      if (hit != null && i == hit - 1) onHitFrame(state);
    };
    t.onComplete = () => _onceDone(state);
    _ticker = t;
  }

  /// 当たりが出るコマに来た(攻撃・魔法の「その瞬間」)。
  void onHitFrame(AState s) {}

  /// 1 回で終わる動きが終わった。
  void _onceDone(AState s) {
    if (s == AState.die) {
      onDied();
      return;
    }
    if (state == s) {
      stun = 0;
      state = AState.idle;
      _rebuild(restart: true);
    }
    onOnceDone(s);
  }

  void onOnceDone(AState s) {}
  void onDied() {}

  // ---- ダメージ ----
  /// 受ける。無敵中は無視。倒れたら true。
  bool hurt(int dmg, {Vector2? from}) {
    if (!alive || invuln > 0) return false;
    hp = math.max(0, hp - dmg);
    if (hp == 0) {
      stun = 99;
      setState(AState.die, force: true);
      return true;
    }
    invuln = invulnSec;
    stun = kHurtStunSec;
    setState(AState.hurt, force: true);
    return false;
  }

  // ---- ループ ----
  @override
  void update(double dt) {
    super.update(dt);
    clock += dt;
    if (invuln > 0) invuln = math.max(0, invuln - dt);
    if (stun > 0 && state != AState.die) stun = math.max(0, stun - dt);
    if (_ticker == null || _key.isEmpty) {
      _rebuild(restart: true);
    } else {
      _rebuild();
    }
    _ticker?.update(dt);
    priority = position.y.round();
  }

  @override
  void render(Canvas canvas) {
    // 影(浮いているものも地面に落とす)
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: bodyR * 2.2, height: bodyR * 0.9), _shadow);
    final c = _clip, t = _ticker;
    if (c == null || t == null) return;
    // 被弾の点滅(無敵のあいだ、一定間隔で薄くする)
    final blink = invuln > 0 && state != AState.die && ((clock * 20).floor() % 2 == 0);
    _paint.color = Color.fromRGBO(255, 255, 255, blink ? 0.45 : 1);
    _paint.colorFilter = glow > 0
        ? ColorFilter.mode(glowColor.withAlpha((glow.clamp(0, 1) * 0.75 * 255).round()), BlendMode.srcATop)
        : null;
    canvas.save();
    if (_flip) canvas.scale(-1, 1);
    t.getSprite().render(canvas,
        position: Vector2(-c.anchorX, -c.anchorY - lift),
        size: Vector2(c.w, c.h),
        overridePaint: _paint);
    canvas.restore();
  }

  /// いま映している動きの名前(テスト・デバッグ用)。
  String get debugKey => _key;
  AState get shownState => _shown;
  int get frameIndex => _ticker?.currentIndex ?? -1;
}
