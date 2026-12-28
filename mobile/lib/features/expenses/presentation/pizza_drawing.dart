import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/theme/palette.dart';
import '../../../core/widgets/widgets.dart';

const _diameter = 176.0;

/// The tint of each member in the drawing (an index into `avatarTints`): their own, or a free one when somebody before
/// them in the list has it, so up to six people always differ. The ring in the member rows uses the same colours.
Map<String, int> sliceTints(List<MemberDto> members, int tintCount) {
  final result = <String, int>{};
  final taken = <int>{};
  for (final m in members) {
    if (taken.add(avatarTintIndex(m.id))) result[m.id] = avatarTintIndex(m.id);
  }
  final free = [for (var i = 0; i < tintCount; i++) if (!taken.contains(i)) i];
  for (final m in members) {
    if (!result.containsKey(m.id)) result[m.id] = free.isEmpty ? avatarTintIndex(m.id) : free.removeAt(0);
  }
  return result;
}

/// Initials per member, told apart when two names start alike: Mohamed is "Mo", then Mohsen is "Mh".
Map<String, String> sliceInitials(List<MemberDto> members) {
  final used = <String>{};
  return {
    for (final m in members)
      m.id: avatarInitialsOptions(m.displayName).firstWhere(used.add, orElse: () => avatarInitials(m.displayName)),
  };
}

/// Above this many slices two letters no longer fit in one, so each slice shows a single letter.
const int _twoLettersUpTo = 12;

/// One pizza cut into [size] slices, filled clockwise from the top and grouped by member in list order. A slice has the
/// foreground of its member's avatar tint and their initials (two members can share a tint); one nobody has is grey with
/// an outline. It is a picture, not a control: [label] says in words what it shows (ITEM_SPLIT_PICKER section 2).
class PizzaDrawing extends StatelessWidget {
  const PizzaDrawing({super.key, required this.members, required this.slices, required this.size, required this.label});

  final List<MemberDto> members;
  final Map<String, int> slices;
  final int size;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tints = sliceTints(members, colors.avatarTints.length);
    final initials = sliceInitials(members);
    final filled = [
      for (final m in members)
        for (var i = 0; i < (slices[m.id] ?? 0); i++)
          _Slice(
            fill: colors.avatarTints[tints[m.id]!].$2,
            ink: colors.avatarTints[tints[m.id]!].$1,
            text: size > _twoLettersUpTo ? avatarInitial(m.displayName) : initials[m.id]!,
          ),
    ];
    return Semantics(
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: CustomPaint(
          size: const Size.square(_diameter),
          painter: _PizzaPainter(
            slices: filled.take(size).toList(),
            size: size,
            empty: colors.hairline,
            outline: colors.outline,
            gap: colors.card,
            style: Theme.of(context).textTheme.labelLarge!.copyWith(fontSize: _diameter * 0.075, height: 1),
          ),
        ),
      ),
    );
  }
}

@immutable
class _Slice {
  const _Slice({required this.fill, required this.ink, required this.text});

  final Color fill;
  final Color ink;
  final String text;

  @override
  bool operator ==(Object other) => other is _Slice && other.fill == fill && other.ink == ink && other.text == text;

  @override
  int get hashCode => Object.hash(fill, ink, text);
}

class _PizzaPainter extends CustomPainter {
  const _PizzaPainter({required this.slices, required this.size, required this.empty, required this.outline, required this.gap, required this.style});

  final List<_Slice> slices;
  final int size;
  final Color empty;
  final Color outline;
  final Color gap;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size box) {
    final center = box.center(Offset.zero);
    final radius = box.shortestSide / 2 - 2;
    final sweep = 2 * math.pi / size;
    // What is left is drawn a little smaller: its outline must not stand out past the slices beside it.
    Path wedge(int i) => Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(Rect.fromCircle(center: center, radius: i < slices.length ? radius : radius - 1.5), -math.pi / 2 + i * sweep, sweep, false)
      ..close();

    Paint line(Color color, {required bool wide}) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = wide ? 3 : 1.5
      ..color = color;

    for (var i = 0; i < size; i++) {
      canvas.drawPath(wedge(i), Paint()..color = i < slices.length ? slices[i].fill : empty);
    }
    for (var i = 0; i < slices.length; i++) {
      canvas.drawPath(wedge(i), line(gap, wide: true));
    }
    // The grey is too close to the sheet to be seen by itself (WCAG 1.4.11), so what is left has an outline.
    for (var i = slices.length; i < size; i++) {
      canvas.drawPath(wedge(i), line(outline, wide: false));
    }
    for (var i = 0; i < slices.length; i++) {
      final angle = -math.pi / 2 + (i + 0.5) * sweep;
      final text = TextPainter(
        text: TextSpan(text: slices[i].text, style: style.copyWith(color: slices[i].ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = center + Offset(math.cos(angle), math.sin(angle)) * (radius * 0.68);
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_PizzaPainter old) =>
      size != old.size || empty != old.empty || outline != old.outline || gap != old.gap || style != old.style || !listEquals(slices, old.slices);
}
