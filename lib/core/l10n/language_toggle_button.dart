import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';

class LanguageToggleButton extends ConsumerWidget {
  const LanguageToggleButton({super.key, this.lightForeground = false});

  final bool lightForeground;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final theme = Theme.of(context);
    final fgColor = lightForeground
        ? Colors.white
        : theme.colorScheme.primary;
    final bgColor = lightForeground
        ? Colors.white.withValues(alpha: 0.16)
        : theme.colorScheme.primaryContainer.withValues(alpha: 0.55);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Tooltip(
        message: language.isSpanish
            ? 'Cambiar idioma a Inglés (EN)'
            : 'Switch language to Spanish (ES)',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            ref.read(appLanguageProvider.notifier).toggleLanguage();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: fgColor.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.language, size: 15, color: fgColor),
                const SizedBox(width: 4),
                Text(
                  language.code,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
