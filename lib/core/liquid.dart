import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import '../data/app_settings.dart';
import 'lean.dart';
import 'platform/device_performance.dart';
import 'platform/platform_detector.dart' show PlatformDetector;
import 'theme.dart';

/// Liquid Glass (Settings > Appearance > Look): controls and panels of clear, bright-edged glass
/// that stretches and settles as it moves. A look beside Kino's own, off unless chosen, and
/// never on a TV of any kind, whatever the setting says (it travels with the account).
///
/// What draws it: small controls are painted ([LiquidDecoration], through `Look.box`); what floats
/// over a page is live glass (widgets/liquid.dart); over a video nothing can see the picture
/// behind Flutter, so the glass there is painted as well.
abstract final class Liquid {
  static bool get on => AppSettings.liquidGlass.value && offered;

  /// Whether this device has the choice at all.
  static bool get offered => !PlatformDetector.isTV();

  /// Painted glass instead of live, everywhere. Live glass is the page behind it drawn again,
  /// blurred and bent, for every frame anything moves: a phone scrolling under a glass navbar
  /// did that a hundred times a second and could not keep up (the user's, 2026-12-20). So a
  /// phone or a tablet has none, and its controls have one line of light, not four gradients.
  /// Also the weakest computers.
  static bool get paintedOnly => handheld || DevicePerformance.isReduced;
  static bool get handheld => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  /// Nothing stretches or springs: the system asks for less motion.
  static bool still(BuildContext context) => Lean.on || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  // ── Springs ──
  static const Curve spring = SpringCurve(damping: 6.2, waves: 1.55);
  static const Curve softSpring = SpringCurve(damping: 7.5, waves: 1.1);

  /// Smoked glass over a dark page, milk glass over a light one; over a picture always smoked.
  static Color tint({bool dark = false, required double alpha}) =>
      (VyseColors.light && !dark ? const Color(0xFFF7F7FA) : const Color(0xFF131316)).withValues(alpha: alpha);

  /// The light on a piece of glass: a sheen falling from its top, and a rim that is brightest
  /// where the light strikes (top left) and where it leaves (bottom right).
  static void light(Canvas canvas, RRect shape, {double strength = 1, bool? onLight}) {
    if (strength <= 0 || shape.width < 2 || shape.height < 2) return;
    lightPath(canvas, Path()..addRRect(shape), shape.outerRect, strength: strength, onLight: onLight, inner: shape.deflate(1));
  }

  static void lightPath(Canvas canvas, Path path, Rect box, {double strength = 1, bool? onLight, RRect? inner}) {
    final day = onLight ?? VyseColors.light;
    final k = strength.clamp(0.0, 1.0);
    final near = math.min(.5, 34 / box.height);
    Color w(double a) => const Color(0xFFFFFFFF).withValues(alpha: a * k);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: day ? [w(.55), w(.12), w(.12), w(.24)] : [w(.13), w(.02), w(.02), w(.06)],
          // (the sheen lies along the edges: on a tall pane it does not run down the middle)
          stops: [0, near, 1 - near * .6, 1],
        ).createShader(box),
    );
    // (the same slant whatever the shape: light comes from one place)
    final reach = math.min(box.width, box.height * 4) / 2;
    final rim = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: day ? [w(1), w(.55), w(.35), w(.95)] : [w(.72), w(.2), w(.1), w(.46)],
      stops: const [0, .34, .66, 1],
    ).createShader(Rect.fromCenter(center: box.center, width: reach * 2, height: box.height));
    if (day) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFF1B2233).withValues(alpha: .11 * k),
      );
    }
    final soft = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [w(day ? .4 : .16), w(0), w(0), w(day ? .25 : .1)],
        stops: [0, near, 1 - near * .7, 1],
      ).createShader(box);
    if (inner != null) {
      canvas.drawRRect(inner.deflate(.6), soft);
    } else {
      canvas.drawPath(path, soft);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = rim,
    );
  }
}

/// A spring from 0 to 1 that passes its end and comes back: [waves] swings, dying by [damping].
class SpringCurve extends Curve {
  const SpringCurve({required this.damping, required this.waves});
  final double damping, waves;

  @override
  double transformInternal(double t) {
    final swing = 1 - math.exp(-damping * t) * math.cos(waves * 2 * math.pi * t);
    // (the last tenth closes what little is left, so it ends exactly at rest)
    return t > .9 ? lerpDouble(swing, 1, (t - .9) * 10)! : swing;
  }
}

/// A box with the light of glass on it. What it is filled with says how much: a see-through
/// fill is clear glass, a solid one (a white button, the accent) only catches a highlight, and
/// an empty one nothing at all, so a control that shows its box under the pointer gains its edge
/// with its fill.
class LiquidDecoration extends BoxDecoration {
  const LiquidDecoration({super.color, super.borderRadius, super.shape});

  static LiquidDecoration _from(BoxDecoration d) => d is LiquidDecoration ? d : LiquidDecoration(color: d.color, borderRadius: d.borderRadius, shape: d.shape);

  @override
  LiquidDecoration scale(double factor) => LiquidDecoration(
    color: Color.lerp(null, color, factor),
    borderRadius: BorderRadiusGeometry.lerp(null, borderRadius, factor),
    shape: shape,
  );

  static LiquidDecoration _mix(BoxDecoration a, BoxDecoration b, double t) => LiquidDecoration(
    color: Color.lerp(a.color, b.color, t),
    borderRadius: BorderRadiusGeometry.lerp(a.borderRadius, b.borderRadius, t),
    shape: t < .5 ? a.shape : b.shape,
  );

  @override
  BoxDecoration? lerpFrom(Decoration? a, double t) => switch (a) {
    null => scale(t),
    final BoxDecoration a => _mix(_from(a), this, t),
    _ => super.lerpFrom(a, t),
  };

  @override
  BoxDecoration? lerpTo(Decoration? b, double t) => switch (b) {
    null => scale(1 - t),
    final BoxDecoration b => _mix(this, _from(b), t),
    _ => super.lerpTo(b, t),
  };

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _LiquidPainter(this);
}

class _LiquidPainter extends BoxPainter {
  _LiquidPainter(this.box);
  final LiquidDecoration box;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final fill = box.color;
    final size = configuration.size;
    if (fill == null || fill.a == 0 || size == null) return;
    final rect = offset & size;
    final shape = box.shape == BoxShape.circle
        ? RRect.fromRectAndRadius(Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2), Radius.circular(rect.shortestSide / 2))
        : (box.borderRadius ?? BorderRadius.zero).resolve(configuration.textDirection).toRRect(rect);
    canvas.drawRRect(shape, Paint()..color = fill);
    // (square corners are a strip across the page, a column of it: not a piece of glass)
    if (shape.tlRadiusX < 1 && shape.brRadiusX < 1 && shape.trRadiusX < 1 && shape.blRadiusX < 1) return;
    // (a white fill means dark surroundings: it is the page's ink)
    final onLight = VyseColors.light && fill.computeLuminance() < .5;
    if (Liquid.handheld) {
      if (fill.a >= .9) return;
      canvas.drawRRect(
        shape.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = (onLight ? const Color(0x141B2233) : const Color(0x24FFFFFF)).withValues(alpha: (onLight ? .08 : .14) * math.min(1, fill.a / .07)),
      );
      return;
    }
    Liquid.light(canvas, shape.deflate(.5), strength: fill.a >= .9 ? .5 : (fill.a / .07), onLight: onLight);
  }
}
