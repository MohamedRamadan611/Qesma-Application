import 'package:flutter/material.dart';

import '../../../core/l10n/generated/app_localizations.dart';

/// Full-screen block shown when the installed build is older than the minimum allowed one. No back, no skip.
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key, required this.onUpdate});

  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.system_update, size: 72, color: theme.colorScheme.primary),
                const SizedBox(height: 24),
                Text(l10n.forceUpdateTitle, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(l10n.forceUpdateBody, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                const SizedBox(height: 32),
                FilledButton(onPressed: onUpdate, child: Text(l10n.forceUpdateAction)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
