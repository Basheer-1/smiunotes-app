import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

abstract final class GlassShape {
  static const double compact = 12;
  static const double control = 12;
  static const double field = 16;
  static const double card = 20;
  static const double raised = 24;
  static const double hero = 28;
  static const double pill = 999;
  static const double edge = 1;

  /// Padding is measured from the inner edge of the parent's border.
  static double innerRadius({
    required double outer,
    required double padding,
    required double border,
    required double natural,
  }) {
    if (outer <= 0) return natural;
    final distance = padding + border;
    final floor = outer / 2;
    final t = ((distance - floor) / (outer * 2 - floor)).clamp(0.0, 1.0).toDouble();
    final ease = t * t * (3 - 2 * t);
    return ui.lerpDouble((outer - distance).clamp(floor, outer), natural, ease)!;
  }

  static BorderRadius corners(double radius) => BorderRadius.circular(radius);

  static BorderRadius inset({
    required double outer,
    required double padding,
    double border = edge,
    double natural = control,
  }) => corners(innerRadius(outer: outer, padding: padding, border: border, natural: natural));

  static RoundedRectangleBorder outline(double radius) =>
      RoundedRectangleBorder(borderRadius: corners(radius));

  static ThemeData theme(ThemeData base) {
    final controlShape = outline(control);
    return base.copyWith(
      cardTheme: CardThemeData(shape: outline(card)),
      dialogTheme: DialogThemeData(shape: outline(raised)),
      bottomSheetTheme: BottomSheetThemeData(shape: outline(raised)),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: controlShape)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: controlShape)),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: controlShape)),
      inputDecorationTheme: InputDecorationThemeData(
        border: OutlineInputBorder(borderRadius: corners(field)),
      ),
    );
  }
}

/// A tinted glass lens with a specular gradient and a contrasting, painted rim.
/// Repeated cards can omit backdrop sampling while keeping the optical layers.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = GlassShape.raised,
    this.blurBackdrop = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blurBackdrop;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final media = MediaQuery.maybeOf(context);
    final solid = media?.highContrast == true;
    final corners = GlassShape.corners(radius);
    final glass = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: solid ? 1 : (dark ? .86 : .81)),
        gradient: solid ? null : LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .26, .66, 1],
          colors: [
            colors.onPrimary.withValues(alpha: dark ? .09 : .27),
            colors.primaryContainer.withValues(alpha: .30),
            colors.surface.withValues(alpha: .14),
            colors.primary.withValues(alpha: dark ? .12 : .08),
          ],
        ),
      ),
      child: CustomPaint(
        foregroundPainter: _GlassRim(radius, colors, solid),
        child: Padding(
          padding: padding.add(const EdgeInsets.all(GlassShape.edge)),
          child: child,
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(color: colors.shadow.withValues(alpha: dark ? .24 : .12),
            blurRadius: 21, offset: const Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: blurBackdrop && !solid
            ? BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: glass)
            : glass,
      ),
    );
  }
}

class _GlassRim extends CustomPainter {
  const _GlassRim(this.radius, this.colors, this.solid);

  final double radius;
  final ColorScheme colors;
  final bool solid;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(bounds, Radius.circular(radius));
    final dark = colors.brightness == Brightness.dark;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = GlassShape.edge
      ..color = colors.outline;
    if (!solid) {
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .38, .70, 1],
        colors: [
          Colors.white.withValues(alpha: dark ? .48 : .93),
          colors.outline.withValues(alpha: .38),
          colors.shadow.withValues(alpha: dark ? .65 : .24),
          colors.primary.withValues(alpha: .44),
        ],
      ).createShader(bounds);
    }
    canvas.drawRRect(shape.deflate(GlassShape.edge / 2), paint);
    if (solid) return;
    paint
      ..shader = null
      ..color = colors.primary.withValues(alpha: dark ? .10 : .07);
    canvas.drawRRect(shape.deflate(GlassShape.edge * 1.5), paint);
  }

  @override
  bool shouldRepaint(_GlassRim oldDelegate) =>
      radius != oldDelegate.radius || colors != oldDelegate.colors || solid != oldDelegate.solid;
}
