import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/features/shared/widgets/pills.dart";

/// A craving chip must size itself to its label.
///
/// A `Container` with a non-null `alignment` expands to fill the width it is
/// given, so a chip inside a `Wrap` would stretch across the whole row -
/// which is exactly what happened in the owner portal, where the status
/// filters rendered as full-width stacked bars instead of a row of pills.
void main() {
  testWidgets("a craving chip is only as wide as its label",
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1000,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                CravingChip(
                  label: "All",
                  icon: "",
                  selected: true,
                  onTap: _noop,
                ),
                CravingChip(
                  label: "Pending",
                  icon: "",
                  selected: false,
                  onTap: _noop,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final chips = tester.widgetList<CravingChip>(find.byType(CravingChip));
    expect(chips.length, 2);

    final sizes = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((c) => tester.getSize(find.byWidget(c)))
        .toList();
    // Two containers per chip: the press/focus wrapper and the pill body.
    // Both must hug the label rather than fill the row.
    expect(sizes.length, 4, reason: "press wrapper + chip body per chip");
    for (final size in sizes) {
      expect(size.width, lessThan(200),
          reason: "a chip must hug its label, not fill the row");
    }

    // Both chips sit on the SAME row (a Wrap, not a stack).
    final first = tester.getTopLeft(find.byType(CravingChip).first);
    final second = tester.getTopLeft(find.byType(CravingChip).last);
    expect(second.dy, first.dy, reason: "the chips belong on one row");
  });

  testWidgets("a chip with an emoji is still only as wide as its label",
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1000,
            child: Wrap(
              spacing: 10,
              children: [
                CravingChip(
                  label: "All cravings",
                  icon: "🔥",
                  selected: true,
                  onTap: _noop,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(AnimatedContainer).first);
    expect(size.width, lessThan(400));
  });
}

void _noop() {}
