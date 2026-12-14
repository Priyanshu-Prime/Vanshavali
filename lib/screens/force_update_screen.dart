import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_spacing.dart';
import '../widgets/common_widgets.dart';

/// Blocking screen shown when this build is below `app_release.min_build`.
/// No way past it except updating.
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key, required this.updateUrl});

  final String updateUrl;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.system_update,
                    size: 96, color: theme.colorScheme.primary),
                const SizedBox(height: AppSpacing.lg),
                Text(l10n.updateRequiredTitle,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                Text(l10n.updateRequiredBody,
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.xl),
                ElevatedButton.icon(
                  icon: const Icon(Icons.download),
                  label: Text(l10n.updateNow),
                  onPressed: () => launchUrl(Uri.parse(updateUrl),
                      mode: LaunchMode.externalApplication),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
