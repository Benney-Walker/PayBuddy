import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The Home balance card. [OpeningIntro] reads where it sits so the splash
/// icon's yellow screen can land exactly on it.
final GlobalKey balanceCardKey = GlobalKey(debugLabel: 'balance-card');

/// Same colours as the Android splash (res/values*/colors.xml).
const Color kSplashLight = Colors.white;
const Color kSplashDark = Color(0xFF121212);

/// Plays once when the app opens (Ben chose option A, 31 Dec; slower, 1 Jan).
///
/// The first frame repeats the phone's splash screen: the launcher icon in a
/// 160dp circle in the middle of the screen. Then the yellow screen of the
/// icon's phone lifts off and glides into the Home balance card while the rest
/// of the icon fades and Home comes in. When there is no balance card yet
/// (before setup is finished), the icon shrinks away and the page fades in.
class OpeningIntro extends StatefulWidget {
  const OpeningIntro({super.key, required this.child});
  final Widget child;

  /// Tests turn this off so they start on a still page.
  static bool enabled = true;

  /// The icon stays still this long before it moves (Ben, 1 Jan: the first
  /// version was too quick to notice).
  static const hold = Duration(milliseconds: 400);

  /// The movement plays this much slower than the first version's 0.78s.
  static const slower = 1.6;

  @override
  State<OpeningIntro> createState() => _OpeningIntroState();
}

class _OpeningIntroState extends State<OpeningIntro> with SingleTickerProviderStateMixin {
  // The timeline is written in the first version's milliseconds ("design ms").
  static const _toCard = 780.0;
  static const _fade = 520.0;

  late final AnimationController _c;
  bool _done = !OpeningIntro.enabled;
  Rect? _card; // where the balance card is, in this widget's coordinates

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this);
    if (_done) return;
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _done = true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      // Remove animations is on in the phone's settings: just show the page.
      setState(() => _done = true);
      return;
    }
    final me = context.findRenderObject() as RenderBox?;
    final card = balanceCardKey.currentContext?.findRenderObject() as RenderBox?;
    if (me != null && card != null && card.hasSize && card.attached) {
      final topLeft = card.localToGlobal(Offset.zero, ancestor: me);
      // Home is drawn 16px low while it waits to slide up: aim for where it ends.
      _card = (topLeft & card.size).shift(const Offset(0, -16));
    }
    // The hold is part of the same animation, so nothing waits on a timer.
    final moveMs = (_card == null ? _fade : _toCard) * OpeningIntro.slower;
    _c.duration = OpeningIntro.hold + Duration(milliseconds: moveMs.round());
    _c.forward();
  }

  /// Where the movement is, in design ms (0 during the hold).
  double get _ms {
    final total = _c.duration?.inMilliseconds ?? 0;
    final elapsed = _c.value * total - OpeningIntro.hold.inMilliseconds;
    return (elapsed / OpeningIntro.slower).clamp(0.0, _card == null ? _fade : _toCard);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final bg = dark ? kSplashDark : kSplashLight;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: _c,
          // Home slides up into place as it appears.
          builder: (context, child) => Transform.translate(offset: Offset(0, 16 * (1 - _homeIn(_ms))), child: child),
          child: widget.child,
        ),
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              painter: _IntroPainter(ms: _ms, card: _card, bg: bg),
            ),
          ),
        ),
      ],
    );
  }

  /// 0 -> 1 as Home comes in.
  double _homeIn(double ms) => Curves.easeOut.transform(_card == null ? _seg(ms, 130, 470) : _seg(ms, 200, 550));
}

double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

/// Draws the splash copy and the moving screen over Home.
class _IntroPainter extends CustomPainter {
  _IntroPainter({required this.ms, required this.card, required this.bg});

  /// Design ms, see [_OpeningIntroState._ms].
  final double ms;
  final Rect? card;
  final Color bg;

  static const _ink = Color(0xFF1C1B17);
  static const _green = Color(0xFF1E7F45);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    // Android 12+ splash: a 240dp icon shown through a 160dp circle.
    const s = 240 / 108;
    Offset u(double x, double y) => centre + Offset((x - 54) * s, (y - 54) * s);
    final screen = Rect.fromPoints(u(40, 33), u(62, 43));
    final screenRadius = 2 * s;

    final toCard = card != null;

    // 1. Page background over Home, fading out as Home comes in.
    final homeIn = toCard ? _seg(ms, 200, 550) : _seg(ms, 130, 470);
    final cover = 1 - Curves.easeOut.transform(homeIn);
    if (cover > 0) canvas.drawRect(Offset.zero & size, Paint()..color = bg.withValues(alpha: cover));
    // The real card stays hidden until the screen lands on it.
    if (toCard && ms < 550) {
      // 16px taller: Home is still sliding up into place.
      final hide = Rect.fromLTRB(card!.left, card!.top, card!.right, card!.bottom + 16);
      canvas.drawRRect(RRect.fromRectAndRadius(hide, const Radius.circular(20)), Paint()..color = bg);
    }

    // 2. The icon (without its screen), fading out.
    final iconT = Curves.easeIn.transform(_seg(ms, 0, 300));
    final iconOpacity = 1 - iconT;
    if (iconOpacity > 0) {
      canvas.save();
      final scale = toCard ? 1 - 0.1 * iconT : 1 - 0.4 * iconT;
      canvas.translate(centre.dx, centre.dy);
      canvas.scale(scale);
      canvas.translate(-centre.dx, -centre.dy);
      canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.black.withValues(alpha: iconOpacity));
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: centre, radius: 80)));
      canvas.drawRect(Rect.fromCircle(center: centre, radius: 80), Paint()..color = kYellow);
      final ink = Paint()..color = _ink;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromPoints(u(36, 28), u(66, 78)), Radius.circular(6 * s)), ink);
      final key = Paint()..color = kYellow;
      for (final y in [50.0, 57.0, 64.0, 71.0]) {
        for (final x in [44.0, 51.0, 58.0]) {
          if (y == 71 && x == 58) continue;
          canvas.drawCircle(u(x, y), 2.4 * s, key);
        }
      }
      canvas.drawCircle(u(67, 70), 13 * s, key);
      canvas.drawCircle(u(67, 70), 10 * s, Paint()..color = _green);
      canvas.drawPath(
        Path()
          ..moveTo(u(61.8, 70.3).dx, u(61.8, 70.3).dy)
          ..lineTo(u(65.6, 74).dx, u(65.6, 74).dy)
          ..lineTo(u(72.4, 66.8).dx, u(72.4, 66.8).dy),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 * s
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      if (!toCard) _drawScreen(canvas, screen, screenRadius, 1, u, s);
      canvas.restore();
      canvas.restore();
    }

    // 3. The screen gliding into the card, then fading to show the card's text.
    if (toCard) {
      final move = Curves.easeInOutCubicEmphasized.transform(_seg(ms, 0, 550));
      final r = Rect.lerp(screen, card, move)!;
      final radius = screenRadius + (20 - screenRadius) * move;
      final opacity = 1 - Curves.easeOut.transform(_seg(ms, 550, 770));
      final lines = 1 - _seg(ms, 0, 150);
      _drawScreen(canvas, r, radius, opacity, u, s, lines: lines);
    }
  }

  void _drawScreen(
    Canvas canvas,
    Rect r,
    double radius,
    double opacity,
    Offset Function(double, double) u,
    double s, {
    double lines = 1,
  }) {
    if (opacity <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(radius)),
      Paint()..color = kYellow.withValues(alpha: opacity),
    );
    if (lines <= 0) return;
    // The two lines on the phone's screen, scaled with it.
    final k = r.width / (22 * s);
    Offset p(double x, double y) => r.topLeft + Offset((x - 40) * s * k, (y - 33) * s * k);
    final h = 1.7 * s * k;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(p(43, 36.2).dx, p(43, 36.2).dy, 9 * s * k, h), Radius.circular(h / 2)),
      Paint()..color = _ink.withValues(alpha: opacity * lines),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(p(43, 39.2).dx, p(43, 39.2).dy, 14 * s * k, h), Radius.circular(h / 2)),
      Paint()..color = _ink.withValues(alpha: 0.45 * opacity * lines),
    );
  }

  @override
  bool shouldRepaint(_IntroPainter old) => old.ms != ms || old.card != card || old.bg != bg;
}
