import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SheetIconButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final Color iconColor;
  final Color backgroundColor;
  final Gradient? gradient;
  final String? tooltip;

  const SheetIconButton({
    super.key,
    required this.child,
    required this.onPressed,
    required this.iconColor,
    required this.backgroundColor,
    this.gradient,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: gradient == null ? backgroundColor : null,
        gradient: gradient,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.borderColor(context).withValues(alpha: 0.8),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: IconTheme(
            data: IconThemeData(color: iconColor),
            child: Center(child: child),
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
