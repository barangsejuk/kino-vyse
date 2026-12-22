// Liquid Glass's widgets (core/liquid.dart says what the look is and when it is on).
//
// Each stands in for the widget the app would have used, and is that widget, untouched, while the
// look is off: a pane for a panel, a dialog, a sheet, a menu, a slider. Pages use these and never
// ask whether the look is on. The only file that knows the liquid_glass_widgets package.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lgw;

import '../core/liquid.dart';
import '../core/look.dart';
import '../core/theme.dart';
import 'common.dart' show Pressable;

/// What floats over a page: blurred, tinted, lit at its edge, and bending what is behind it there.
class LiquidPane extends StatelessWidget {
  const LiquidPane({super.key, required this.child, this.radius = Look.panel, this.padding = EdgeInsets.zero, this.painted = false, this.dark = false, this.tint = .52});
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Over a video: painted glass, denser, as nothing can blur the picture behind Flutter.
  final bool painted;

  /// Smoked whatever the app's colours (over a picture, in a player).
  final bool dark;

  /// How much the glass is tinted: more where there is more to read.
  final double tint;

  @override
  Widget build(BuildContext context) {
    final inside = Padding(padding: padding, child: child);
    final coming = LiquidIn.maybeOf(context);
    if (coming == null) return _at(context, 1, inside);
    return AnimatedBuilder(
      animation: coming,
      child: inside,
      builder: (context, child) {
        final leaving = coming.status == AnimationStatus.reverse;
        final v = (leaving ? const Interval(.15, 1) : const Interval(0, .45, curve: Curves.easeOut)).transform(coming.value.clamp(0.0, 1.0));
        // (the glass itself never goes through a fade: a blur inside one sees nothing behind it)
        return _at(context, v, Opacity(opacity: v, child: child));
      },
    );
  }

  Widget _at(BuildContext context, double v, Widget child) {
    final flat = painted || Liquid.paintedOnly;
    final round = BorderRadius.circular(radius);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: flat
                ? DecoratedBox(decoration: BoxDecoration(borderRadius: round, color: Liquid.tint(dark: dark, alpha: (painted ? tint : .96) * v)))
                : _LiveGlass(radius: radius, dark: dark, tint: tint, shown: v),
          ),
        ),
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _PaneLight(radius, v, VyseColors.light && !dark)))),
        ClipRRect(borderRadius: round, child: child),
      ],
    );
  }
}

/// The live glass: the package's own, which bends light where the renderer can (Impeller: iPhone,
/// Mac, Android) and blurs elsewhere; there a thin band along the edge is lit by what is behind
/// it, as a thick edge is.
class _LiveGlass extends StatelessWidget {
  const _LiveGlass({required this.radius, required this.dark, required this.tint, required this.shown});
  final double radius, tint, shown;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final bends = ui.ImageFilter.isShaderFilterSupported;
    final day = VyseColors.light && !dark;
    return LayoutBuilder(
      builder: (context, c) {
        final r = math.min(radius, c.biggest.shortestSide / 2);
        final glass = lgw.AdaptiveGlass(
          shape: lgw.LiquidRoundedSuperellipse(borderRadius: r),
          quality: bends ? lgw.GlassQuality.premium : lgw.GlassQuality.standard,
          settings: (day ? lgw.LiquidGlassSettings.ios27Light : lgw.LiquidGlassSettings.ios27Dark).copyWith(
            visibility: shown,
            glassColor: Liquid.tint(dark: dark, alpha: tint),
            blur: 9,
            shadowElevation: 0,
            shadow: const [],
          ),
          child: const SizedBox.expand(),
        );
        if (bends) return glass;
        return Stack(
          fit: StackFit.expand,
          children: [
            glass,
            if (shown == 1)
              ClipPath(
                clipper: _EdgeBand(r),
                child: BackdropFilter(
                  filter: const ui.ColorFilter.matrix([1.45, 0, 0, 0, 3, 0, 1.45, 0, 0, 3, 0, 0, 1.45, 0, 3, 0, 0, 0, 1, 0]),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EdgeBand extends CustomClipper<Path> {
  const _EdgeBand(this.radius);
  final double radius;

  @override
  Path getClip(Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(outer)
      ..addRRect(outer.deflate(2));
  }

  @override
  bool shouldReclip(_EdgeBand old) => old.radius != radius;
}

/// Only the light of glass, to lay over a panel that draws itself.
class LiquidEdge extends CustomPainter {
  const LiquidEdge({required this.radius, this.strength = 1});
  final double radius, strength;

  @override
  void paint(Canvas canvas, Size size) => _PaneLight(radius, strength, false).paint(canvas, size);

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(LiquidEdge oldDelegate) => oldDelegate.radius != radius || oldDelegate.strength != strength;
}

class _PaneLight extends CustomPainter {
  const _PaneLight(this.radius, this.strength, this.day);
  final double radius, strength;
  final bool day;

  @override
  void paint(Canvas canvas, Size size) => Liquid.light(
    canvas,
    RRect.fromRectAndRadius((Offset.zero & size).deflate(.5), Radius.circular(math.min(radius, size.shortestSide / 2))),
    strength: strength,
    onLight: day,
  );

  @override
  bool shouldRepaint(_PaneLight old) => old.radius != radius || old.strength != strength || old.day != day;
}

// ───────────────────────── Coming and going ─────────────────────────

/// Tells the glass of a route that is opening how far it has come.
class LiquidIn extends InheritedWidget {
  const LiquidIn({super.key, required this.animation, required super.child});
  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LiquidIn>()?.animation;

  @override
  bool updateShouldNotify(LiquidIn old) => old.animation != animation;
}

/// Grows out of the middle with a spring, and is drawn back into it.
Widget _swell(BuildContext context, Animation<double> a, Widget child) {
  const small = .82;
  if (Liquid.still(context)) return LiquidIn(animation: a, child: child);
  return LiquidIn(
    animation: a,
    child: AnimatedBuilder(
      animation: a,
      child: child,
      builder: (context, child) {
        final t = a.value.clamp(0.0, 1.0);
        final leaving = a.status == AnimationStatus.reverse;
        final s = small + (1 - small) * (leaving ? Curves.easeOut.transform(t) : Liquid.softSpring.transform(t));
        // (taller before it is wide, as a drop is)
        final w = math.sin(t * math.pi) * (leaving ? -.04 : .03);
        return Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(s * (1 - w), s * (1 + w), 1), child: child);
      },
    ),
  );
}

/// [showDialog]; in Liquid Glass the dialog springs out of the middle.
Future<T?> showVyseDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  bool useRootNavigator = true,
  bool useSafeArea = true,
  RouteSettings? routeSettings,
}) {
  if (!Liquid.on) {
    return showDialog<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      useRootNavigator: useRootNavigator,
      useSafeArea: useSafeArea,
      routeSettings: routeSettings,
    );
  }
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  return navigator.push(
    _GlassRoute<T>(
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrierColor ?? Colors.black.withValues(alpha: VyseColors.light ? .22 : .42),
      transitionDuration: const Duration(milliseconds: 520),
      leaves: const Duration(milliseconds: 260),
      settings: routeSettings,
      pageBuilder: (context, _, _) {
        final page = themes.wrap(Builder(builder: builder));
        return useSafeArea ? SafeArea(child: page) : page;
      },
      transitionBuilder: (context, a, _, child) => _swell(context, a, child),
    ),
  );
}

/// [Dialog], as a pane of glass.
class VyseDialog extends StatelessWidget {
  const VyseDialog({super.key, this.child, this.backgroundColor, this.insetPadding, this.shape, this.clipBehavior, this.elevation, this.alignment, this.surfaceTintColor});
  final Widget? child;
  final Color? backgroundColor, surfaceTintColor;
  final EdgeInsets? insetPadding;
  final ShapeBorder? shape;
  final Clip? clipBehavior;
  final double? elevation;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    if (!Liquid.on) {
      return Dialog(
        backgroundColor: backgroundColor,
        surfaceTintColor: surfaceTintColor,
        insetPadding: insetPadding,
        shape: shape,
        clipBehavior: clipBehavior,
        elevation: elevation,
        alignment: alignment,
        child: child,
      );
    }
    final inside = child ?? const SizedBox();
    final corner = switch (shape) {
      RoundedRectangleBorder(:final borderRadius) => borderRadius.resolve(Directionality.of(context)).topLeft.x,
      _ => 34.0,
    };
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: insetPadding,
      elevation: 0,
      alignment: alignment,
      // (a clear dialog brings a panel of its own)
      child: backgroundColor?.a == 0 ? _Come(child: inside) : LiquidPane(radius: math.max(30, corner), tint: .74, child: inside),
    );
  }
}

/// Fades in with its route.
class _Come extends StatelessWidget {
  const _Come({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final a = LiquidIn.maybeOf(context);
    return a == null ? child : FadeTransition(opacity: a.drive(CurveTween(curve: const Interval(0, .5))), child: child);
  }
}

/// [AlertDialog], as a pane of glass.
class VyseAlertDialog extends StatelessWidget {
  const VyseAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.icon,
    this.backgroundColor,
    this.surfaceTintColor,
    this.shape,
    this.titlePadding,
    this.contentPadding,
    this.actionsPadding,
    this.insetPadding,
    this.scrollable = false,
    this.titleTextStyle,
    this.contentTextStyle,
    this.actionsAlignment,
    this.elevation,
  });
  final Widget? title, content, icon;
  final List<Widget>? actions;
  final Color? backgroundColor, surfaceTintColor;
  final ShapeBorder? shape;
  final EdgeInsetsGeometry? titlePadding, contentPadding, actionsPadding;
  final EdgeInsets? insetPadding;
  final bool scrollable;
  final TextStyle? titleTextStyle, contentTextStyle;
  final MainAxisAlignment? actionsAlignment;
  final double? elevation;

  @override
  Widget build(BuildContext context) {
    if (!Liquid.on) {
      return AlertDialog(
        title: title,
        content: content,
        actions: actions,
        icon: icon,
        backgroundColor: backgroundColor,
        surfaceTintColor: surfaceTintColor,
        shape: shape,
        titlePadding: titlePadding,
        contentPadding: contentPadding,
        actionsPadding: actionsPadding,
        insetPadding: insetPadding,
        scrollable: scrollable,
        titleTextStyle: titleTextStyle,
        contentTextStyle: contentTextStyle,
        actionsAlignment: actionsAlignment,
        elevation: elevation,
      );
    }
    final text = Theme.of(context).textTheme;
    final head = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) Padding(padding: const EdgeInsets.fromLTRB(26, 24, 26, 0), child: Center(child: icon)),
        if (title != null)
          Padding(
            padding: titlePadding ?? EdgeInsets.fromLTRB(26, 24, 26, content == null ? 20 : 0),
            child: DefaultTextStyle(
              style: titleTextStyle ?? text.headlineSmall!,
              child: Semantics(namesRoute: true, container: true, child: title),
            ),
          ),
      ],
    );
    final body = content == null
        ? null
        : Padding(
            padding: contentPadding ?? EdgeInsets.fromLTRB(26, title == null ? 22 : 14, 26, 22),
            child: DefaultTextStyle(
              style: contentTextStyle ?? text.bodyMedium!,
              child: Semantics(container: true, explicitChildNodes: true, child: content),
            ),
          );
    return VyseDialog(
      insetPadding: insetPadding,
      shape: shape,
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (scrollable)
              Flexible(
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, ?body]),
                ),
              )
            else ...[
              head,
              if (body != null) Flexible(child: body),
            ],
            if (actions != null)
              Padding(
                padding: actionsPadding ?? const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: OverflowBar(
                  alignment: actionsAlignment ?? MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 8,
                  overflowSpacing: 4,
                  children: actions!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// [showModalBottomSheet]; in Liquid Glass the sheet floats clear of the screen's edges.
Future<T?> showVyseSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  Color? barrierColor,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
}) {
  final glass = Liquid.on && backgroundColor?.a != 0;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: glass ? Colors.transparent : backgroundColor,
    barrierColor: barrierColor ?? (glass ? Colors.black.withValues(alpha: VyseColors.light ? .18 : .36) : null),
    shape: shape,
    clipBehavior: glass ? Clip.none : clipBehavior,
    constraints: constraints,
    isScrollControlled: isScrollControlled,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    showDragHandle: glass ? false : showDragHandle,
    useSafeArea: useSafeArea,
    routeSettings: routeSettings,
    elevation: glass ? 0 : null,
    builder: !glass
        ? builder
        : (context) {
            final foot = MediaQuery.viewPaddingOf(context).bottom;
            final inset = math.max(8.0, foot * .5);
            return Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 8, inset),
              child: LiquidPane(
                radius: 36,
                tint: .72,
                // (what is inside keeps clear of the system's bar by what the sheet has not done)
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(padding: MediaQuery.paddingOf(context).copyWith(bottom: math.max(0, foot - inset))),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          width: 38,
                          height: 4.5,
                          decoration: BoxDecoration(color: VyseColors.ink.withValues(alpha: .28), borderRadius: BorderRadius.circular(3)),
                        ),
                      ),
                      Flexible(child: Builder(builder: builder)),
                    ],
                  ),
                ),
              ),
            );
          },
  );
}

/// A dialog's route that leaves quicker than it comes.
class _GlassRoute<T> extends RawDialogRoute<T> {
  _GlassRoute({required super.pageBuilder, super.barrierDismissible, super.barrierColor, super.barrierLabel, super.transitionDuration, required this.leaves, super.transitionBuilder, super.settings});
  final Duration leaves;

  @override
  Duration get reverseTransitionDuration => leaves;
}

/// A panel beside what opened it ([from]), as the notices are: a drop buds out of the button on a
/// thread, lets go and pours open; closed, the panel draws itself together into a drop again and
/// the button takes it back in. [place] lays it out in the page.
Future<T?> showLiquidPanel<T>(BuildContext context, {required Rect from, required SingleChildLayoutDelegate place, required WidgetBuilder builder, String label = 'Menu', bool root = true, bool overVideo = false}) =>
    Navigator.of(context, rootNavigator: root).push(
      _GlassRoute<T>(
        barrierDismissible: true,
        barrierLabel: label,
        barrierColor: Colors.black.withValues(alpha: .12),
        transitionDuration: const Duration(milliseconds: 560),
        leaves: const Duration(milliseconds: 360),
        transitionBuilder: (context, _, _, child) => child,
        pageBuilder: (context, animation, _) => _Pour(animation: animation, from: from, place: place, builder: builder, overVideo: overVideo),
      ),
    );

class _Pour extends StatefulWidget {
  const _Pour({required this.animation, required this.from, required this.place, required this.builder, required this.overVideo});

  /// Painted and smoked: nothing can blur the video behind Flutter.
  final bool overVideo;
  final Animation<double> animation;
  final Rect from;
  final SingleChildLayoutDelegate place;
  final WidgetBuilder builder;

  @override
  State<_Pour> createState() => _PourState();
}

class _PourState extends State<_Pour> {
  late final _place = _Placed(widget.place);

  /// How far open it was when it was closed: one shut while it still opens goes back from there.
  double _shutAt = 1;

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_turned);
  }

  void _turned(AnimationStatus s) {
    if (s == AnimationStatus.reverse) _shutAt = math.max(.01, widget.animation.value);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_turned);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = Liquid.still(context), flat = widget.overVideo || Liquid.paintedOnly;
    return AnimatedBuilder(
      animation: widget.animation,
      child: Material(type: MaterialType.transparency, child: Builder(builder: widget.builder)),
      builder: (context, child) {
        final leaving = widget.animation.status == AnimationStatus.reverse || widget.animation.status == AnimationStatus.dismissed;
        final t = leaving ? (widget.animation.value / _shutAt).clamp(0.0, 1.0) : widget.animation.value;
        final pour = still ? _PourAt.still(t) : (leaving ? _PourAt.leaving(1 - t) : _PourAt.coming(t));
        final shape = _PourClip(_place, widget.from, pour);
        final haze = Liquid.handheld ? 0.0 : (1 - pour.words) * 9;
        return Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: ClipPath(
                clipper: shape,
                child: flat
                    ? ColoredBox(color: Liquid.tint(dark: widget.overVideo, alpha: .96 * pour.strength))
                    : BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 12 * pour.strength, sigmaY: 12 * pour.strength, tileMode: TileMode.mirror),
                        child: ColoredBox(color: Liquid.tint(alpha: .68 * pour.strength)),
                      ),
              ),
            ),
            IgnorePointer(child: CustomPaint(painter: _PourLight(shape, day: VyseColors.light && !widget.overVideo))),
            IgnorePointer(
              ignoring: leaving,
              child: ClipPath(
                clipper: shape,
                child: CustomSingleChildLayout(
                  delegate: _place,
                  child: Opacity(
                    opacity: pour.words,
                    child: ImageFiltered(
                      enabled: haze > .2,
                      imageFilter: ui.ImageFilter.blur(sigmaX: haze, sigmaY: haze, tileMode: TileMode.decal),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// [of], remembering where it put the panel.
class _Placed extends SingleChildLayoutDelegate {
  _Placed(this.of);
  final SingleChildLayoutDelegate of;
  Rect panel = Rect.zero;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => of.getConstraintsForChild(constraints);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final at = of.getPositionForChild(size, childSize);
    panel = at & childSize;
    return at;
  }

  @override
  bool shouldRelayout(_Placed oldDelegate) => oldDelegate.of != of;
}

/// A moment of the pour.
class _PourAt {
  const _PourAt({required this.out, required this.wide, required this.tall, required this.thread, required this.words, required this.strength, required this.ripple, this.stretch = 0});

  /// How far the drop has come out of the button (0 in it, 1 hanging clear of it); how far it has
  /// opened across and down; how thick the thread it hangs on is.
  final double out, wide, tall, thread;

  /// How clear what is in the panel is; how much glass there is at all; the ring that runs round
  /// the button as the drop leaves it or goes back in; how drawn out the drop is by its speed.
  final double words, strength, ripple, stretch;

  static double _part(double t, double a, double b, [Curve c = Curves.linear]) => Interval(a, b, curve: c).transform(t);

  static _PourAt coming(double t) => _PourAt(
    out: _part(t, 0, .4, const SpringCurve(damping: 6.5, waves: .9)),
    wide: _part(t, .15, .9, Liquid.softSpring),
    tall: _part(t, .22, 1, Liquid.softSpring),
    thread: t >= 1 ? 0 : 1 - _part(t, .16, .38),
    words: _part(t, .36, .68, Curves.easeOut),
    strength: _part(t, 0, .08),
    ripple: math.sin(_part(t, 0, .3) * math.pi),
    stretch: math.sin(_part(t, 0, .24) * math.pi) * .35,
  );

  /// [e]: how much of its leaving is done.
  static _PourAt leaving(double e) => _PourAt(
    out: 1 - _part(e, .56, .92, Curves.easeInCubic),
    // (it starts to go at once, and the far edges come in first)
    wide: 1 - _part(e, 0, .56, Curves.easeInOutCubic),
    tall: 1 - _part(e, 0, .5, Curves.easeInOutCubic),
    thread: _part(e, .34, .6, Curves.easeOut),
    words: 1 - _part(e, 0, .26, Curves.easeOut),
    strength: 1 - _part(e, .86, 1),
    ripple: math.sin(_part(e, .7, 1) * math.pi),
    stretch: math.sin(_part(e, .5, .95) * math.pi) * .45,
  );

  static _PourAt still(double t) => _PourAt(out: 1, wide: 1, tall: 1, thread: 0, words: t, strength: t, ripple: 0);
}

class _PourClip extends CustomClipper<Path> {
  _PourClip(this.place, this.from, this.at);

  (Rect, Path)? _made;
  final _Placed place;
  final Rect from;
  final _PourAt at;

  RRect get button => RRect.fromRectAndRadius(from, Radius.circular(from.shortestSide / 2));

  /// (asked for three times a frame: by the glass, its light and what is in it)
  @override
  Path getClip(Size size) {
    final made = _made;
    if (made != null && made.$1 == place.panel) return made.$2;
    final path = _make();
    _made = (place.panel, path);
    return path;
  }

  Path _make() {
    final panel = place.panel;
    if (panel.isEmpty) return Path();
    if (at.out == 1 && at.wide == 1 && at.tall == 1 && at.thread == 0) return Path()..addRRect(RRect.fromRectAndRadius(panel, const Radius.circular(Look.panel)));
    final down = panel.center.dy >= from.center.dy, way = down ? 1.0 : -1.0;
    final edge = down ? from.bottom : from.top;
    final bw = math.min((from.width * .7).clamp(34.0, 62.0), panel.width), bh = math.min(34.0, panel.height);
    final cx = from.center.dx.clamp(panel.left + bw / 2, panel.right - bw / 2);
    // the drop: from inside the button to where it hangs under it (or over it)
    final cy = ui.lerpDouble(from.center.dy, edge + way * (bh / 2 + 16), at.out)!;
    final drop = Rect.fromCenter(center: Offset(cx, cy), width: bw * (1 - at.stretch * .4), height: bh * (1 + at.stretch));
    double mix(double a, double b, double k) => a + (b - a) * k;
    final l = mix(drop.left, panel.left, at.wide), r = mix(drop.right, panel.right, at.wide);
    final t = mix(drop.top, panel.top, at.tall), b = mix(drop.bottom, panel.bottom, at.tall);
    final body = Rect.fromLTRB(math.min(l, r - 6), math.min(t, b - 6), r, b);
    var path = Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(math.min(Look.panel, body.shortestSide / 2))));
    if (at.thread > 0) {
      // wide where it leaves the button, thin in the middle, wide again at the drop
      final near = down ? body.top : body.bottom, foot = near + way * math.min(body.height * .4, bh * .5);
      final root = edge - way * 6, mid = (edge + near) / 2;
      final base = math.min(from.width * .42, 12 + 16 * at.thread), thin = 1 + 9 * at.thread, hold = math.min(body.width * .4, bw * .42);
      final thread = Path()
        ..moveTo(cx - base, root)
        ..cubicTo(cx - base * .5, edge, cx - thin, mid - way * 4, cx - thin, mid)
        ..cubicTo(cx - thin, mid + way * 5, cx - hold, near, cx - hold, foot)
        ..lineTo(cx + hold, foot)
        ..cubicTo(cx + hold, near, cx + thin, mid + way * 5, cx + thin, mid)
        ..cubicTo(cx + thin, mid - way * 4, cx + base * .5, edge, cx + base, root)
        ..close();
      path = Path.combine(PathOperation.union, path, thread);
    }
    // (what is still in the button is behind it)
    return from.isEmpty ? path : Path.combine(PathOperation.difference, path, Path()..addRRect(button));
  }

  @override
  bool shouldReclip(_PourClip oldClipper) => oldClipper.at != at || oldClipper.from != from;
}

class _PourLight extends CustomPainter {
  const _PourLight(this.shape, {required this.day});
  final _PourClip shape;
  final bool day;

  @override
  void paint(Canvas canvas, Size size) {
    final path = shape.getClip(size), at = shape.at;
    Liquid.lightPath(canvas, path, path.getBounds(), strength: at.strength, onLight: day);
    if (at.ripple > 0 && !shape.from.isEmpty) Liquid.light(canvas, shape.button.inflate(4 * at.ripple), strength: at.ripple, onLight: day);
  }

  @override
  bool shouldRepaint(_PourLight oldDelegate) => true;
}

/// [PopupMenuButton], its menu a drop of glass out of the button.
class VyseMenuButton<T> extends StatelessWidget {
  const VyseMenuButton({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.onOpened,
    this.onCanceled,
    this.initialValue,
    this.tooltip,
    this.child,
    this.icon,
    this.iconSize,
    this.color,
    this.shape,
    this.padding = const EdgeInsets.all(8),
    this.offset = Offset.zero,
    this.constraints,
    this.position,
    this.enabled = true,
    this.elevation,
    this.iconColor,
    this.borderRadius,
    this.useRootNavigator = false,
  });
  final bool useRootNavigator;
  final PopupMenuItemBuilder<T> itemBuilder;
  final ValueChanged<T>? onSelected;
  final VoidCallback? onOpened, onCanceled;
  final T? initialValue;
  final String? tooltip;
  final Widget? child, icon;
  final double? iconSize, elevation;
  final Color? color, iconColor;
  final ShapeBorder? shape;
  final EdgeInsetsGeometry padding;
  final Offset offset;
  final BoxConstraints? constraints;
  final PopupMenuPosition? position;
  final bool enabled;
  final BorderRadius? borderRadius;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(context, rootNavigator: useRootNavigator).overlay!.context.findRenderObject()! as RenderBox;
    final items = itemBuilder(context);
    if (items.isEmpty) return;
    onOpened?.call();
    final picked = await _drop<T>(
      context: context,
      root: useRootNavigator,
      at: MatrixUtils.transformRect(box.getTransformTo(overlay), Offset.zero & box.size),
      items: items,
      constraints: constraints,
    );
    if (!context.mounted) return;
    picked == null ? onCanceled?.call() : onSelected?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    if (!Liquid.on) {
      return PopupMenuButton<T>(
        itemBuilder: itemBuilder,
        onSelected: onSelected,
        onOpened: onOpened,
        onCanceled: onCanceled,
        initialValue: initialValue,
        tooltip: tooltip,
        icon: icon,
        iconSize: iconSize,
        iconColor: iconColor,
        color: color,
        shape: shape,
        padding: padding,
        offset: offset,
        constraints: constraints,
        position: position,
        enabled: enabled,
        elevation: elevation,
        borderRadius: borderRadius,
        useRootNavigator: useRootNavigator,
        child: child,
      );
    }
    final tip = tooltip ?? MaterialLocalizations.of(context).showMenuTooltip;
    final inner = child;
    return Builder(
      builder: (context) {
        final open = enabled ? () => _open(context) : null;
        return inner != null
            ? Pressable(
                onTap: open,
                tooltip: tip,
                focusRadius: borderRadius?.topLeft.x ?? Look.control,
                builder: (context, _, pressed) => Squish(scale: pressed ? .95 : 1, duration: Look.quick, child: inner),
              )
            : IconButton(onPressed: open, icon: icon ?? Icon(Icons.adaptive.more), iconSize: iconSize, color: iconColor, padding: padding, tooltip: tip);
      },
    );
  }
}

/// [showMenu]; in Liquid Glass a drop that grows out of [position].
Future<T?> showVyseMenu<T>({
  required BuildContext context,
  required RelativeRect position,
  required List<PopupMenuEntry<T>> items,
  Color? color,
  ShapeBorder? shape,
  BoxConstraints? constraints,
  T? initialValue,
  double? elevation,
  bool useRootNavigator = false,
}) {
  if (!Liquid.on) {
    return showMenu<T>(
      elevation: elevation,
      context: context,
      position: position,
      items: items,
      color: color,
      shape: shape,
      constraints: constraints,
      initialValue: initialValue,
      useRootNavigator: useRootNavigator,
    );
  }
  final page = (Navigator.of(context, rootNavigator: useRootNavigator).overlay!.context.findRenderObject()! as RenderBox).size;
  // (a point is given as a rectangle turned inside out: what matters is where it starts)
  final right = page.width - position.right, bottom = page.height - position.bottom;
  final at = Rect.fromLTRB(position.left, position.top, math.max(position.left, right), math.max(position.top, bottom));
  final point = position.left == position.right || at.width > page.width * .6 || at.height > page.height * .5;
  return _drop<T>(context: context, at: point ? position.toRect(Offset.zero & page).topLeft & Size.zero : at, items: items, constraints: constraints, root: useRootNavigator);
}

/// [items] in a drop of glass that grows out of [at], a place in the navigator's overlay.
Future<T?> _drop<T>({required BuildContext context, required Rect at, required List<PopupMenuEntry<T>> items, BoxConstraints? constraints, required bool root}) => showLiquidPanel<T>(
  context,
  from: at,
  root: root,
  place: LiquidBeside(at),
  builder: (context) => ConstrainedBox(
    constraints: constraints ?? const BoxConstraints(minWidth: 168, maxWidth: 300),
    child: IntrinsicWidth(
      stepWidth: 8,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        // (as Material's own menu says it to a screen reader)
        child: Semantics(
          role: ui.SemanticsRole.menu,
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
        ),
      ),
    ),
  ),
);

/// Under what it came from, or over it where there is more room; never off the page.
class LiquidBeside extends SingleChildLayoutDelegate {
  const LiquidBeside(this.at);
  final Rect at;
  static const _edge = 12.0, _gap = 6.0;

  bool _down(Size page) => page.height - at.bottom >= 260 || page.height - at.bottom >= at.top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints(
    maxWidth: math.max(0, constraints.maxWidth - _edge * 2),
    maxHeight: math.max(0, math.min(460, (_down(constraints.biggest) ? constraints.maxHeight - at.bottom : at.top) - _gap - _edge)),
  );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    // (from the right half of the page it lines up with the button's right edge)
    final x = at.center.dx > size.width / 2 ? at.right - childSize.width : at.left;
    return Offset(x.clamp(_edge, math.max(_edge, size.width - childSize.width - _edge)), _down(size) ? at.bottom + _gap : at.top - _gap - childSize.height);
  }

  @override
  bool shouldRelayout(LiquidBeside oldDelegate) => oldDelegate.at != at;
}

// ───────────────────────── Controls ─────────────────────────

/// [AnimatedScale] for a control that gives under a press. Glass swells under the finger instead,
/// and wobbles as it is let go.
class Squish extends StatefulWidget {
  const Squish({super.key, required this.scale, required this.duration, required this.child, this.curve = Curves.linear});
  final double scale;
  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  State<Squish> createState() => _SquishState();
}

class _SquishState extends State<Squish> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  static double _of(double scale) => scale < 1 ? 1 + (1 - scale).clamp(0.0, .12) * .8 : scale;

  @override
  void didUpdateWidget(Squish old) {
    super.didUpdateWidget(old);
    if (old.scale == widget.scale) return;
    if (!Liquid.on) {
      _c?.value = _of(widget.scale);
      return;
    }
    final c = _c ??= AnimationController.unbounded(vsync: this, value: _of(old.scale));
    final to = _of(widget.scale);
    if (Liquid.still(context)) {
      c.value = to;
      return;
    }
    const firm = SpringDescription(mass: 1, stiffness: 520, damping: 26), loose = SpringDescription(mass: 1, stiffness: 420, damping: 14);
    c.animateWith(SpringSimulation(widget.scale < 1 ? firm : loose, c.value, to, c.velocity));
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Liquid.on) return AnimatedScale(scale: widget.scale, duration: widget.duration, curve: widget.curve, child: widget.child);
    final c = _c;
    if (c == null) return Transform.scale(scale: _of(widget.scale), child: widget.child);
    return AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (context, child) {
        final s = c.value;
        // (wide while it is thin: there is as much of it as before)
        final jelly = (c.velocity * .03).clamp(-.035, .035);
        return Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(s + jelly, s - jelly, 1), child: child);
      },
    );
  }
}

/// The package's switch: it lifts into a lens under the finger and can be dragged. The control
/// round it owns the focus.
class LiquidSwitch extends StatelessWidget {
  const LiquidSwitch({super.key, required this.value, required this.onChanged, this.color});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: lgw.GlassSwitch(
      value: value,
      onChanged: onChanged,
      activeColor: color ?? VyseColors.accent,
      inactiveColor: VyseColors.ink.withValues(alpha: .16),
      width: 58,
    ),
  );
}

/// [Switch].
class VyseSwitch extends StatelessWidget {
  const VyseSwitch({super.key, required this.value, required this.onChanged, this.activeThumbColor});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeThumbColor;

  @override
  Widget build(BuildContext context) => Liquid.on
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: LiquidSwitch(value: value, onChanged: onChanged, color: activeThumbColor),
        )
      : Switch(value: value, activeThumbColor: activeThumbColor, onChanged: onChanged);
}

/// [Slider], with a thumb of glass. It takes its colours from the [SliderTheme] round it, and
/// keeps everything the plain one does (keys, steps, its track's own shape).
class VyseSlider extends StatelessWidget {
  const VyseSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.onChangeStart,
    this.onChangeEnd,
    this.semanticFormatterCallback,
    this.activeColor,
    this.inactiveColor,
    this.focusNode,
  });
  final double value, min, max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged, onChangeStart, onChangeEnd;
  final SemanticFormatterCallback? semanticFormatterCallback;
  final Color? activeColor, inactiveColor;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final slider = Slider(
      value: value,
      onChanged: onChanged,
      min: min,
      max: max,
      divisions: divisions,
      label: label,
      onChangeStart: onChangeStart,
      onChangeEnd: onChangeEnd,
      semanticFormatterCallback: semanticFormatterCallback,
      activeColor: activeColor,
      inactiveColor: inactiveColor,
      focusNode: focusNode,
    );
    if (!Liquid.on) return slider;
    final theme = SliderTheme.of(context);
    return SliderTheme(
      data: theme.copyWith(trackHeight: math.max(theme.trackHeight ?? 4, 5), thumbShape: const LiquidThumb(), overlayShape: SliderComponentShape.noOverlay),
      child: slider,
    );
  }
}

/// A slider's thumb: a white bead at rest, a clear lens, larger, while it is held.
class LiquidThumb extends SliderComponentShape {
  const LiquidThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 16);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final held = activationAnimation.value;
    final w = 22 + 12 * held, h = 15 + 9 * held;
    final bead = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: w, height: h), Radius.circular(h / 2));
    final canvas = context.canvas;
    canvas.drawRRect(
      bead.shift(const Offset(0, 1)),
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawRRect(bead, Paint()..color = Colors.white.withValues(alpha: 1 - .7 * held));
    Liquid.light(canvas, bead, strength: .4 + .6 * held, onLight: false);
  }
}

// ───────────────────────── The drop that marks where you are ─────────────────────────

/// Round a row (or a column) of choices: a drop of glass lies under the one called [selected] and
/// flows to the next when that changes, its front ahead of its back. Each choice is a
/// [LiquidSpot]. Nothing at all while the look is off.
class LiquidTrack extends StatefulWidget {
  const LiquidTrack({super.key, required this.selected, required this.child, this.inset = EdgeInsets.zero, this.radius = 999, this.color, this.onDark = false});
  final Object? selected;
  final Widget child;

  /// How far inside the choice's own box the drop sits.
  final EdgeInsets inset;
  final double radius;
  final Color? color;

  /// Over a picture, whatever the app's colours.
  final bool onDark;

  @override
  State<LiquidTrack> createState() => _LiquidTrackState();
}

class _LiquidTrackState extends State<LiquidTrack> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);
  final _spots = <Object?, BuildContext>{};
  final _key = GlobalKey();

  /// Where the drop was last drawn, and where it was when the choice changed: it flows on from
  /// there, even out of the middle of another move. Null: there was none.
  Rect? _last, _start;

  @override
  void didUpdateWidget(LiquidTrack old) {
    super.didUpdateWidget(old);
    if (old.selected == widget.selected) return;
    _start = _last;
    if (Liquid.on && !Liquid.still(context)) {
      _c.forward(from: 0);
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Rect? _rect(Object? id) {
    final spot = _spots[id];
    if (spot == null || !spot.mounted) return null;
    final box = spot.findRenderObject(), me = _key.currentContext?.findRenderObject();
    if (box is! RenderBox || me is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(box.getTransformTo(me), Offset.zero & box.size);
  }

  @override
  Widget build(BuildContext context) {
    if (!Liquid.on) return widget.child;
    return _Spots(
      state: this,
      child: CustomPaint(key: _key, painter: _DropPainter(this), child: widget.child),
    );
  }
}

class _Spots extends InheritedWidget {
  const _Spots({required this.state, required super.child});
  final _LiquidTrackState state;

  @override
  bool updateShouldNotify(_Spots old) => old.state != state;
}

/// One of a [LiquidTrack]'s choices.
class LiquidSpot extends StatefulWidget {
  const LiquidSpot({super.key, required this.id, required this.child});
  final Object? id;
  final Widget child;

  @override
  State<LiquidSpot> createState() => _LiquidSpotState();
}

class _LiquidSpotState extends State<LiquidSpot> {
  _LiquidTrackState? _track;

  void _enter() => _track?._spots[widget.id] = context;

  void _leave(Object? id) {
    final spots = _track?._spots;
    if (spots != null && spots[id] == context) spots.remove(id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = context.dependOnInheritedWidgetOfExactType<_Spots>()?.state;
    if (now != _track) _leave(widget.id);
    _track = now;
    _enter();
  }

  @override
  void didUpdateWidget(LiquidSpot old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _leave(old.id);
    _enter();
  }

  @override
  void dispose() {
    _leave(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _DropPainter extends CustomPainter {
  _DropPainter(this.s) : super(repaint: s._c);
  final _LiquidTrackState s;

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget;
    final t = s._c.value;
    final from = t < 1 ? s._start : null;
    var strength = 1.0;
    final to = s._rect(w.selected);
    if (to == null) {
      // nothing picked any more: it draws itself together and is gone
      final gone = Curves.easeInOut.transform((t * 2.4).clamp(0.0, 1.0));
      s._last = null;
      if (from == null || gone == 1) return;
      _draw(canvas, Rect.fromCenter(center: from.center, width: from.width * (1 - gone * .6), height: from.height * (1 - gone * .35)), 1 - gone);
      return;
    }
    var r = to;
    if (from != null) {
      // the edge that leads gets there first and runs a little past; the other catches up
      final lead = Liquid.spring.transform(t), trail = Liquid.softSpring.transform(const Interval(.12, 1).transform(t));
      double edge(double a, double b, bool leads) => a + (b - a) * (leads ? lead : trail);
      final dx = to.center.dx - from.center.dx, dy = to.center.dy - from.center.dy;
      final l = edge(from.left, to.left, dx < 0), right = edge(from.right, to.right, dx >= 0);
      final top = edge(from.top, to.top, dy < 0), bottom = edge(from.bottom, to.bottom, dy >= 0);
      r = Rect.fromLTRB(math.min(l, right - 8), math.min(top, bottom - 8), right, bottom);
      // longer is thinner
      final stretch = ((lead - trail).abs() * .22).clamp(0.0, .16);
      r = dx.abs() >= dy.abs()
          ? Rect.fromCenter(center: r.center, width: r.width, height: r.height * (1 - stretch))
          : Rect.fromCenter(center: r.center, width: r.width * (1 - stretch), height: r.height);
    } else if (t < 1) {
      // the first: it swells up in its place
      final come = Liquid.spring.transform(t);
      strength = Curves.easeOut.transform((t * 3).clamp(0.0, 1.0));
      r = Rect.fromCenter(center: to.center, width: to.width * (.45 + .55 * come), height: to.height * (.6 + .4 * come));
    }
    s._last = r;
    _draw(canvas, r, strength);
  }

  void _draw(Canvas canvas, Rect r, double strength) {
    final w = s.widget;
    r = w.inset.deflateRect(r);
    if (r.width <= 0 || r.height <= 0) return;
    final drop = RRect.fromRectAndRadius(r, Radius.circular(math.min(w.radius, r.shortestSide / 2)));
    final day = VyseColors.light && !w.onDark;
    final fill = w.color ?? Colors.white.withValues(alpha: day ? .75 : .17);
    canvas.drawRRect(drop, Paint()..color = fill.withValues(alpha: fill.a * strength));
    Liquid.light(canvas, drop.deflate(.5), strength: strength, onLight: day);
  }

  @override
  bool shouldRepaint(_DropPainter oldDelegate) => true;
}
