import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'app_overlays.dart';
import 'avatars.dart';
import 'member_avatar.dart';

/// What a screen reader says for one avatar: what is visible in the picture. [key] must be a known key.
String avatarLabel(AppLocalizations l10n, String key) => [
      l10n.avatarPerson01, l10n.avatarPerson02, l10n.avatarPerson03, l10n.avatarPerson04, l10n.avatarPerson05,
      l10n.avatarPerson06, l10n.avatarPerson07, l10n.avatarPerson08, l10n.avatarPerson09, l10n.avatarPerson10,
      l10n.avatarPerson11, l10n.avatarPerson12, l10n.avatarPerson13, l10n.avatarPerson14, l10n.avatarPerson15,
      l10n.avatarPerson16, l10n.avatarPerson17, l10n.avatarPerson18, l10n.avatarPerson19, l10n.avatarPerson20,
    ][avatarKeys.indexOf(key)];

/// The result of the picker; `key: null` is the "no avatar" choice.
typedef AvatarChoice = ({String? key});

/// Grid of the bundled avatars, "no avatar" first. A tap chooses and closes; dismissing returns null (no change).
Future<AvatarChoice?> showAvatarPicker(BuildContext context, {required String memberId, required String name, String? selected}) {
  final l10n = AppLocalizations.of(context);
  final current = avatarAsset(selected) == null ? null : selected;
  return showAppBottomSheet<AvatarChoice>(
    context,
    title: l10n.avatarPickerTitle,
    child: Builder(
      builder: (sheet) => Wrap(
        alignment: WrapAlignment.center,
        spacing: QesmaSpacing.sm,
        runSpacing: QesmaSpacing.sm,
        children: [
          for (final key in <String?>[null, ...avatarKeys])
            _Cell(
              key: ValueKey('avatar-option-${key ?? 'none'}'),
              label: key == null ? l10n.avatarNone : avatarLabel(l10n, key),
              selected: key == current,
              onTap: () => Navigator.of(sheet).pop<AvatarChoice>((key: key)),
              child: MemberAvatar(memberId: memberId, name: name, avatarKey: key, size: 72),
            ),
        ],
      ),
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({super.key, required this.label, required this.selected, required this.onTap, required this.child});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        // Selected is a thick ring AND a check badge: never colour alone.
        child: Stack(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? colors.primary : Colors.transparent, width: 3)),
              child: child,
            ),
            if (selected)
              PositionedDirectional(
                end: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: colors.card, shape: BoxShape.circle),
                  child: Icon(Icons.check_circle, size: 24, color: colors.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The current avatar with a button that opens the picker.
class AvatarField extends StatelessWidget {
  const AvatarField({super.key, required this.memberId, required this.name, required this.avatarKey, required this.onChanged});

  final String memberId;
  final String name;
  final String? avatarKey;

  /// Null disables the button (a save is in flight).
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final change = onChanged;
    final open = change == null
        ? null
        : () async {
            final choice = await showAvatarPicker(context, memberId: memberId, name: name, selected: avatarKey);
            if (choice != null) change(choice.key);
          };
    final spoken = name.trim().isEmpty ? l10n.avatarButton : l10n.avatarChangeFor(name.trim());
    final current = avatarAsset(avatarKey) == null ? l10n.avatarNone : avatarLabel(l10n, avatarKey!);
    return Semantics(
      container: true,
      button: true,
      enabled: open != null,
      label: spoken,
      value: current,
      onTap: open,
      excludeSemantics: true,
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(QesmaRadii.control),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(QesmaSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MemberAvatar(memberId: memberId, name: name, avatarKey: avatarKey, size: 72),
                const SizedBox(height: QesmaSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_outlined, size: 18, color: context.colors.primary),
                    const SizedBox(width: QesmaSpacing.xs),
                    Flexible(child: Text(l10n.avatarButton, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: context.colors.primary))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
