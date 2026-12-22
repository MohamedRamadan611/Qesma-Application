import 'package:flutter/material.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/errors/api_problem.dart';
import '../../../core/errors/error_copy.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';
import 'group_dialogs.dart';

/// Add or edit a member (P4): the avatar, one name field (max 40), inline `DUPLICATE_MEMBER_NAME`
/// error with the suggestion, no colour picker. [onSave] returns the failure or null.
///
/// A linked member's avatar is their profile's (A202): [linked] hides the picker; for the viewer ([onOpenProfile]
/// set) a button closes the sheet and opens the profile instead.
Future<void> showMemberNameSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  String initialName = '',
  String? memberId,
  String? initialAvatar,
  bool linked = false,
  VoidCallback? onOpenProfile,
  required Future<ApiFailure?> Function(String name, String? avatarKey) onSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
      child: _MemberNameSheet(title: title, subtitle: subtitle, initialName: initialName, memberId: memberId, initialAvatar: initialAvatar, linked: linked, onOpenProfile: onOpenProfile, onSave: onSave),
    ),
  );
}

class _MemberNameSheet extends StatefulWidget {
  const _MemberNameSheet({required this.title, required this.subtitle, required this.initialName, required this.memberId, required this.initialAvatar, required this.linked, required this.onOpenProfile, required this.onSave});

  final String title;
  final String? subtitle;
  final String initialName;
  final String? memberId;
  final String? initialAvatar;
  final bool linked;
  final VoidCallback? onOpenProfile;
  final Future<ApiFailure?> Function(String name, String? avatarKey) onSave;

  @override
  State<_MemberNameSheet> createState() => _MemberNameSheetState();
}

class _MemberNameSheetState extends State<_MemberNameSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  late String? _avatar = widget.initialAvatar;
  bool _saving = false;
  ApiFailure? _failure;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() {
      _saving = true;
      _failure = null;
    });
    final failure = await widget.onSave(name, _avatar);
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    final duplicate = failure != null && codeOf(failure) == ApiErrorCode.duplicateMemberName;
    final name = _name.text.trim();

    return AppBottomSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      action: ListenableBuilder(
        listenable: _name,
        builder: (context, _) => AppButton(
          label: l10n.memberSave,
          icon: Icons.check,
          loading: _saving,
          onPressed: !_saving && _name.text.trim().isNotEmpty ? _save : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.linked)
            ListenableBuilder(
              listenable: _name,
              builder: (context, _) => AvatarField(
                memberId: widget.memberId ?? 'new',
                name: _name.text,
                avatarKey: _avatar,
                onChanged: _saving ? null : (key) => setState(() => _avatar = key),
              ),
            )
          else ...[
            Center(child: MemberAvatar(memberId: widget.memberId ?? 'new', name: widget.initialName, avatarKey: widget.initialAvatar, size: 72)),
            if (widget.onOpenProfile case final open?)
              AppButton(
                label: l10n.avatarYoursInProfile,
                icon: Icons.person_outline,
                variant: AppButtonVariant.text,
                onPressed: () {
                  Navigator.of(context).pop();
                  open();
                },
              )
            else
              Padding(
                padding: const EdgeInsets.all(QesmaSpacing.sm),
                child: Text(l10n.avatarFromTheirAccount, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
          const SizedBox(height: QesmaSpacing.md),
          AppTextField(
            controller: _name,
            label: l10n.memberNameLabel,
            maxLength: 40,
            enabled: !_saving,
            autofocus: true,
            textInputAction: TextInputAction.done,
            errorText: duplicate ? errorCopyFor(l10n, failure, memberName: name).message : null,
          ),
          if (failure != null && !duplicate) ...[
            const SizedBox(height: QesmaSpacing.md),
            ErrorBanner(errorCopyFor(l10n, failure).message),
          ],
        ],
      ),
    );
  }
}
