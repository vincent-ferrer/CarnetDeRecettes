import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Carte translucide avec flou d'arrière-plan : imitation du style « verre »
/// (le rendu Liquid Glass natif d'iOS n'est pas disponible dans Flutter).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 22,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final shape = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: shape,
            border: Border.all(color: c.glassBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}
