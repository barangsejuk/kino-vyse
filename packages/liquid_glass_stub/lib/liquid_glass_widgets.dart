// What lib/widgets/liquid.dart asks of the liquid_glass_widgets package, for the LG webOS build
// (tool/webos/stage.py): the same names, drawing nothing. Liquid Glass is never on on a TV
// (lib/core/liquid.dart), so none of it is ever built there.
import 'package:flutter/widgets.dart';

enum GlassQuality { minimal, standard, premium }

class LiquidRoundedSuperellipse {
  const LiquidRoundedSuperellipse({required this.borderRadius});
  final double borderRadius;
}

class LiquidGlassSettings {
  const LiquidGlassSettings();
  static const ios27Light = LiquidGlassSettings();
  static const ios27Dark = LiquidGlassSettings();

  LiquidGlassSettings copyWith({double? visibility, Color? glassColor, double? blur, double? shadowElevation, List<BoxShadow>? shadow}) => this;
}

class AdaptiveGlass extends StatelessWidget {
  const AdaptiveGlass({super.key, required this.shape, required this.settings, required this.child, this.quality = GlassQuality.standard});
  final LiquidRoundedSuperellipse shape;
  final LiquidGlassSettings settings;
  final GlassQuality quality;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class GlassSwitch extends StatelessWidget {
  const GlassSwitch({super.key, required this.value, required this.onChanged, this.activeColor, this.inactiveColor, this.width = 63});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor, inactiveColor;
  final double width;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
