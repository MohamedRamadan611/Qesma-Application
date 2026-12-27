import 'package:flutter/material.dart';

import '../theme/qesma_text.dart';
import '../theme/palette.dart';
import 'avatars.dart';

/// Deterministic tint for a member: the same id always gets the same colour. Integer
/// hash only (no money, no randomness) so it is stable across launches and devices.
int avatarTintIndex(String memberId) {
  var hash = 17;
  for (final unit in memberId.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash % QesmaPalette.light.avatarTints.length; // both palettes have the same number of tints
}

/// First letter of a name, upper-cased for Latin scripts; '?' for an empty name.
String avatarInitial(String name) {
  for (final rune in name.trim().runes) {
    final ch = String.fromCharCode(rune);
    if (RegExp(r'\p{L}|\p{N}', unicode: true).hasMatch(ch)) return ch.toUpperCase();
  }
  return '?';
}

/// Two letters for a slice of the drawing: the first of the first two words ("Mohamed Ramadan" is MR), or the first two
/// of one word ("Abdullah" is Ab).
String avatarInitials(String name) => avatarInitialsOptions(name).first;

/// Every pair of letters that can stand for [name], best first, to tell apart two names that start alike. Arabic letters
/// that are not neighbours in the name are kept apart so they do not join into a word.
List<String> avatarInitialsOptions(String name) {
  final words = [
    for (final word in name.trim().split(RegExp(r'\s+')))
      [for (final m in RegExp(r'\p{L}|\p{N}', unicode: true).allMatches(word)) m[0]!],
  ].where((letters) => letters.isNotEmpty).toList();
  if (words.isEmpty) return const ['?'];
  final first = words.first.first.toUpperCase();
  final rest = words.first.skip(1).toList();
  return [
    for (final word in words.skip(1)) '$first\u200c${word.first.toUpperCase()}',
    for (var i = 0; i < rest.length; i++) i == 0 ? '$first${rest[i]}' : '$first\u200c${rest[i]}',
    first,
  ];
}

/// Round avatar: the bundled illustration of [avatarKey], else the member's initial on a tinted circle. No photos.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({super.key, required this.memberId, required this.name, required this.avatarKey, this.size = 40, this.semanticLabel});

  final String memberId;
  final String name;
  final String? avatarKey;
  final double size;

  /// Set only when the name is not shown next to the avatar; otherwise it is decoration.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.colors.avatarTints[avatarTintIndex(memberId)];
    final asset = avatarAsset(avatarKey);
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(
        avatarInitial(name),
        style: QesmaText.amountSmall().copyWith(color: fg, fontSize: size * 0.42, height: 1),
        textScaler: TextScaler.noScaling,
      ),
    );
    final avatar = asset == null
        ? initial
        : ClipOval(
            child: Image.asset(asset, width: size, height: size, filterQuality: FilterQuality.medium, gaplessPlayback: true),
          );
    return semanticLabel == null
        ? ExcludeSemantics(child: avatar)
        : Semantics(label: semanticLabel, image: true, child: ExcludeSemantics(child: avatar));
  }
}
