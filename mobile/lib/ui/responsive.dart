import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Screen-size rules shared by every page: phones get the Figma layout as drawn,
/// wider screens keep the content at a readable width and centre it.
abstract final class Breakpoints {
  /// Forms and sign-in pages never get wider than this.
  static const formMaxWidth = 480.0;

  /// Lists and the dashboard never get wider than this.
  static const contentMaxWidth = 960.0;

  /// From this width the dashboard shows its cards in two columns.
  static const twoColumns = 720.0;

  static double horizontalPadding(double width) => width >= 600 ? 32 : 24;
}

/// Centres [child] and caps its width.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = Breakpoints.contentMaxWidth});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// A scrollable page whose [footer] sticks to the bottom when the content is short
/// and scrolls with it when the content is long (small phones, big text, keyboard open).
class ScrollWithFooter extends StatelessWidget {
  const ScrollWithFooter({
    super.key,
    required this.content,
    this.footer = const [],
    this.maxWidth = Breakpoints.formMaxWidth,
    this.topPadding = 16,
  });

  final List<Widget> content;
  final List<Widget> footer;
  final double maxWidth;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Centre the column with side padding rather than a width limit: padding
        // is honoured when the footer is measured, a width limit is not.
        final pad = Breakpoints.horizontalPadding(box.maxWidth);
        final side = math.max(pad, (box.maxWidth - maxWidth) / 2);

        // Only the footer is measured to fill the leftover space, so the content
        // may hold anything (text fields, animations) without overflowing.
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, topPadding, side, 0),
              sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content),
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, footer.isEmpty ? 0 : 24, side, 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: footer,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
