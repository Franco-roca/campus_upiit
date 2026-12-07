import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum BannerTone { info, warning, danger, success }

/// Contenedor sobrio con borde de 1px para avisos, advertencias o errores.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.message,
    this.title,
    this.tone = BannerTone.info,
    this.action,
  });

  final String? title;
  final String message;
  final BannerTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final (bg, fg, icon) = switch (tone) {
      BannerTone.danger => (
          palette.dangerSurface,
          palette.dangerText,
          Icons.error_outline,
        ),
      BannerTone.warning => (
          palette.warningSurface,
          palette.warningText,
          Icons.warning_amber_rounded,
        ),
      BannerTone.success => (
          palette.successSurface,
          palette.successText,
          Icons.check_circle_outline,
        ),
      BannerTone.info => (
          palette.subtleFill,
          palette.textPrimary,
          Icons.info_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: tone == BannerTone.info
              ? palette.border
              : fg.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 19, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null) ...<Widget>[
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: tone == BannerTone.info ? palette.textSecondary : fg,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...<Widget>[
            const SizedBox(width: 12),
            action!,
          ],
        ],
      ),
    );
  }
}
