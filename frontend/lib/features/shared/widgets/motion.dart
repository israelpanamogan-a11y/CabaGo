/// Entrance and hover motion, lifted from the reference site.
///
/// The reference is built from a handful of repeating ideas:
///
/// | idea                | reference                          | Flutter        |
/// |---------------------|------------------------------------|----------------|
/// | content rises in    | `.reveal`, `rise` keyframes        | [Reveal]       |
/// | masked word reveal  | `.letter`, `data-letters`          | [TextReveal]   |
/// | pill hover scale    | `.pill:hover { scale(1.04) }`      | [HoverScale]   |
///
/// They all follow the same two rules as the rest of the app:
///   * one motion language (`Motion` in `app_tokens.dart`), and
///   * the in-app "Reduce motion" switch / the OS setting wins
///     ([MotionPrefs]): content is simply shown, never moved.
///
/// Everything here is a one-shot animation. Nothing repeats, so
/// `pumpAndSettle()` in tests still terminates.
library;

import "dart:async";
import "dart:math" as math;
import "dart:ui" as ui;

import "package:flutter/material.dart";
import "package:flutter/physics.dart";
import "package:flutter/rendering.dart" show RenderAbstractViewport;
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";

/// A one-shot fade + rise (the reference's `.reveal` / `rise`).
///
/// ```dart
/// Reveal(child: RestaurantCard(...))                 // plays on mount
/// Reveal(scrollTrigger: true, delay: ...)            // plays when scrolled in
/// Reveal(distance: -14)                              // drops down instead
/// Reveal(startScale: .96, child: heroPhoto)          // zoom + fade
/// ```
///
/// The animation is played once. Wrapping many siblings with increasing
/// [delay] produces the reference's staggered table/row entrance.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = Motion.reveal,
    this.distance = 34,
    this.startOpacity = 0,
    this.startScale = 1,
    this.blur = 0,
    this.scrollTrigger = false,
    this.play = true,
    this.replayKey,
  })  : assert(startOpacity >= 0 && startOpacity <= 1),
        assert(startScale > 0);

  final Widget child;

  /// Hold before the movement starts. Ramp this across siblings to stagger.
  final Duration delay;

  /// How long the movement itself takes (the delay is on top).
  final Duration duration;

  /// Pixels the child starts away from its final spot. Positive = below
  /// (rises up), negative = above (drops down).
  final double distance;

  /// Opacity at the start of the movement (0 = fade in from invisible).
  final double startOpacity;

  /// Scale at the start of the movement (1 = no zoom).
  final double startScale;

  /// Gaussian blur at the start, in logical pixels (0 = crisp).
  final double blur;

  /// Wait until the child is scrolled into view instead of playing on mount.
  /// No-op when the child is not inside a scrollable: it plays on mount.
  final bool scrollTrigger;

  /// Set false to keep the child settled (e.g. while data is still loading).
  final bool play;

  /// Change this to replay the entrance (a fresh page/step).
  final Object? replayKey;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _t;

  ScrollPosition? _position;
  bool _ready = false;
  bool _done = false;

  Duration get _total => widget.delay + widget.duration;

  @override
  void initState() {
    super.initState();
    final total = _total.inMilliseconds;
    _controller = AnimationController(
      vsync: this,
      duration: total <= 0 ? const Duration(milliseconds: 1) : _total,
    );
    final start = total <= 0
        ? 0.0
        : (widget.delay.inMilliseconds / total).clamp(0.0, 1.0);
    _t = _controller.drive(
      CurveTween(
        curve: Interval(start, 1, curve: Motion.outExpo),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;

    if (!widget.play || MotionPrefs.gate(context)) {
      _controller.value = 1;
      _done = true;
      return;
    }
    if (widget.scrollTrigger && _attachScroll()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStart());
    } else {
      _controller.forward();
    }
  }

  /// Returns true when a scroll position was found and a trigger is needed.
  bool _attachScroll() {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return false;
    try {
      _position = scrollable.position;
    } catch (_) {
      // The Scrollable has not created its position yet; try after layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _position == null && _attachScroll()) _maybeStart();
      });
      return false;
    }
    _position!.addListener(_maybeStart);
    return true;
  }

  void _maybeStart() {
    if (!mounted || _done) return;
    if (!_isVisible()) return;
    _done = true;
    _position?.removeListener(_maybeStart);
    _controller.forward();
  }

  /// Is the child inside the scrollable's viewport right now?
  bool _isVisible() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return false;
    }
    final position = _position;
    if (position == null || !position.hasViewportDimension) return true;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport == null) return true;

    final top = viewport.getOffsetToReveal(renderObject, 0).offset;
    final bottom = top + renderObject.size.height;
    final visibleTop = position.pixels;
    final visibleBottom = position.pixels + position.viewportDimension;
    const margin = 24.0;
    // Already scrolled past (e.g. a tab switch kept a deeper scroll offset):
    // show it instead of leaving it hidden above the viewport.
    if (bottom < visibleTop) return true;
    return bottom >= visibleTop + margin && top <= visibleBottom - margin;
  }

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.replayKey == widget.replayKey) return;
    if (widget.replayKey == null) return;
    _replay();
  }

  void _replay() {
    _position?.removeListener(_maybeStart);
    _position = null;
    if (MotionPrefs.gate(context)) {
      _controller.value = 1;
      _done = true;
      return;
    }
    if (widget.scrollTrigger && _attachScroll()) {
      _done = false;
      _maybeStart();
      return;
    }
    _done = true;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _position?.removeListener(_maybeStart);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final t = _t.value;
        if (t >= 1) return child!;
        Widget out = child!;
        if (widget.blur > 0) {
          final sigma = widget.blur * (1 - t);
          if (sigma > 0.05) {
            out = ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: out,
            );
          }
        }
        if (widget.startScale != 1) {
          final scale = widget.startScale + (1 - widget.startScale) * t;
          out = Transform.scale(scale: scale, child: out);
        }
        if (widget.distance != 0) {
          out = Transform.translate(
            offset: Offset(0, widget.distance * (1 - t)),
            child: out,
          );
        }
        final opacity = (widget.startOpacity + (1 - widget.startOpacity) * t)
            .clamp(0.0, 1.0);
        return opacity >= 1 ? out : Opacity(opacity: opacity, child: out);
      },
    );
  }
}

/// A [Reveal] per word, masked by a clip and staggered left-to-right, the
/// reference's `.letter` / `data-letters` reveal.
///
/// ```dart
/// TextReveal(
///   "Hungry in three easy moves",
///   style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
/// )
///
/// TextReveal.lines([
///   RevealLine("Your next great", style: inkStyle),
///   RevealLine("bite, delivered.", style: brandStyle),
/// ])
/// ```
///
/// The full string stays available to screen readers through one
/// [Semantics] label; the visual words are excluded from the semantics tree.
/// Reduce motion renders a plain [Text] instead.
class TextReveal extends StatefulWidget {
  const TextReveal(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.delay = Duration.zero,
    this.stagger = const Duration(milliseconds: 34),
    this.duration = const Duration(milliseconds: 520),
    this.rise = 1.18,
    this.blur = 0,
    this.wordSpacing = 0.26,
    this.maxLines,
  })  : lines = null,
        super();

  const TextReveal.lines(
    this.lines, {
    super.key,
    this.textAlign = TextAlign.start,
    this.delay = Duration.zero,
    this.stagger = const Duration(milliseconds: 34),
    this.duration = const Duration(milliseconds: 520),
    this.rise = 1.18,
    this.blur = 0,
    this.wordSpacing = 0.26,
    this.maxLines,
  })  : text = "",
        style = null,
        super();

  /// A single run of copy; `\n` starts a new line.
  final String text;

  /// Multi-part copy (different colours/weights per line).
  final List<RevealLine>? lines;

  final TextStyle? style;
  final TextAlign textAlign;

  /// Hold before the first word moves.
  final Duration delay;

  /// Gap between consecutive words.
  final Duration stagger;

  /// How long one word takes to rise out of its mask.
  final Duration duration;

  /// Starting distance, as a multiple of the font size.
  final double rise;

  /// Gaussian blur at the start, in logical pixels.
  final double blur;

  /// Word gap, as a multiple of the font size.
  final double wordSpacing;

  final int? maxLines;

  @override
  State<TextReveal> createState() => _TextRevealState();
}

/// One line inside [TextReveal.lines].
class RevealLine {
  const RevealLine(this.text, {this.style});

  final String text;
  final TextStyle? style;
}

class _TextRevealState extends State<TextReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_WordTiming> _timings;
  bool _plain = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1));
    _prepare();
  }

  void _prepare() {
    final words = _layoutWords();
    final count = words.fold<int>(0, (sum, line) => sum + line.words.length);
    final total = widget.delay +
        widget.stagger * (count <= 1 ? 0 : count - 1) +
        widget.duration;
    _controller.duration = total;

    var index = 0;
    _timings = [];
    for (final line in words) {
      // One timing per word, in global reading order.
      for (var i = 0; i < line.words.length; i++) {
        final start = widget.delay + widget.stagger * index;
        _timings.add(_WordTiming(
          start: start,
          end: start + widget.duration,
          total: total,
        ));
        index++;
      }
    }
  }

  @override
  void didUpdateWidget(TextReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = oldWidget.text != widget.text ||
        oldWidget.lines != widget.lines ||
        oldWidget.delay != widget.delay ||
        oldWidget.stagger != widget.stagger ||
        oldWidget.duration != widget.duration;
    if (!changed) return;
    _prepare();
    if (!_plain) _controller.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read the switch once the theme/media query is available.
    if (MotionPrefs.gate(context)) {
      _plain = true;
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  List<_LineWords> _layoutWords() {
    final lines = widget.lines;
    if (lines != null) {
      return [
        for (final line in lines)
          for (final part in line.text.split("\n"))
            _LineWords(_words(part), line.style ?? widget.style),
      ];
    }
    return [
      for (final part in widget.text.split("\n"))
        _LineWords(_words(part), widget.style),
    ];
  }

  static List<String> _words(String line) =>
      line.split(" ").where((word) => word.isNotEmpty).toList(growable: false);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  TextAlign get _columnAlign => widget.textAlign;

  @override
  Widget build(BuildContext context) {
    final lines = _layoutWords();
    if (_plain) {
      final style = widget.style;
      if (widget.lines == null) {
        return Text(
          widget.text,
          style: style,
          textAlign: widget.textAlign,
          maxLines: widget.maxLines,
        );
      }
      return Column(
        crossAxisAlignment: _crossAxis,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final line in lines)
            Text(
              line.words.join(" "),
              style: line.style,
              textAlign: widget.textAlign,
              maxLines: widget.maxLines,
            ),
        ],
      );
    }

    var wordIndex = 0;
    final children = <Widget>[
      for (final line in lines)
        Wrap(
          alignment: _wrapAlignment,
          spacing: _spacingFor(line.style),
          runSpacing: 0,
          children: [
            for (final word in line.words) ...[
              _RevealedWord(
                key: ValueKey(wordIndex),
                word: word,
                style: line.style,
                timing: _timings[wordIndex++],
                controller: _controller,
                rise: widget.rise,
                blur: widget.blur,
              ),
            ],
          ],
        ),
    ];

    return Semantics(
      label: _plainText(lines),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: _crossAxis,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  String _plainText(List<_LineWords> lines) =>
      lines.map((line) => line.words.join(" ")).join("\n");

  CrossAxisAlignment get _crossAxis {
    switch (_columnAlign) {
      case TextAlign.center:
        return CrossAxisAlignment.center;
      case TextAlign.right:
      case TextAlign.end:
        return CrossAxisAlignment.end;
      default:
        return CrossAxisAlignment.start;
    }
  }

  WrapAlignment get _wrapAlignment {
    switch (_columnAlign) {
      case TextAlign.center:
        return WrapAlignment.center;
      case TextAlign.right:
      case TextAlign.end:
        return WrapAlignment.end;
      default:
        return WrapAlignment.start;
    }
  }

  double _spacingFor(TextStyle? style) {
    final size = style?.fontSize ?? 16;
    return size * widget.wordSpacing;
  }
}

class _LineWords {
  _LineWords(this.words, this.style);

  final List<String> words;
  final TextStyle? style;
}

class _WordTiming {
  const _WordTiming({
    required this.start,
    required this.end,
    required this.total,
  });

  final Duration start;
  final Duration end;
  final Duration total;

  double get startFraction => total.inMilliseconds <= 0
      ? 0
      : start.inMilliseconds / total.inMilliseconds;

  double get endFraction =>
      total.inMilliseconds <= 0 ? 1 : end.inMilliseconds / total.inMilliseconds;
}

class _RevealedWord extends StatelessWidget {
  const _RevealedWord({
    super.key,
    required this.word,
    required this.style,
    required this.timing,
    required this.controller,
    required this.rise,
    required this.blur,
  });

  final String word;
  final TextStyle? style;
  final _WordTiming timing;
  final AnimationController controller;
  final double rise;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final fontSize = style?.fontSize ?? 16;
    final distance = fontSize * rise;
    final interval = Interval(
      timing.startFraction,
      timing.endFraction.clamp(timing.startFraction, 1),
      curve: Motion.outExpo,
    );

    return ClipRect(
      child: AnimatedBuilder(
        animation: controller,
        child: Text(word, style: style, maxLines: 1),
        builder: (context, child) {
          final t = interval.transform(controller.value);
          if (t >= 1) return child!;
          Widget out = child!;
          if (blur > 0) {
            final sigma = blur * (1 - t);
            if (sigma > 0.05) {
              out = ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: out,
              );
            }
          }
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, distance * (1 - t)),
              child: out,
            ),
          );
        },
      ),
    );
  }
}

/// Scales its child up on pointer hover — the reference's
/// `.pill:hover { transform: scale(1.04) }`.
///
/// Scale is a paint-time transform: it never changes layout, so hover cannot
/// nudge neighbouring widgets. Reduce motion keeps scale at 1.
class HoverScale extends StatefulWidget {
  const HoverScale({
    super.key,
    required this.child,
    this.scale = 1.04,
    this.enabled = true,
    this.cursor = SystemMouseCursors.click,
  });

  final Widget child;
  final double scale;
  final bool enabled;
  final MouseCursor cursor;

  @override
  State<HoverScale> createState() => _HoverScaleState();
}

class _HoverScaleState extends State<HoverScale> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final active = _hover && widget.enabled && !MotionPrefs.gate(context);
    return MouseRegion(
      cursor: widget.enabled ? widget.cursor : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: active ? widget.scale : 1,
        duration: Motion.fast,
        curve: Motion.outExpo,
        child: widget.child,
      ),
    );
  }
}

/// The release spring: a shallow overshoot back to 1.0, never a bounce loop.
const SpringDescription _releaseSpring =
    SpringDescription(mass: 1, stiffness: 400, damping: 14);

/// Press + hover scale with a physical release.
///
/// ```dart
/// PressScale(onTap: open, child: pill)          // 0.94 down, spring back
/// PressScale(onTap: ..., hoverScale: 1.02, ...) // quieter hover lift
/// ```
///
/// The scale is paint-time only, so a pressed card never nudges its
/// neighbours. Leaving the pointer while pressed cancels the click (the
/// [GestureDetector] `onTapCancel` path) and returns to rest without the
/// overshoot. Reduce motion keeps the scale at 1 and calls the callback
/// immediately on release.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onHoverChanged,
    this.onPressedChanged,
    this.enabled = true,
    this.pressScale = Motion.pressScale,
    this.hoverScale = Motion.hoverScale,
    this.cursor = SystemMouseCursors.click,
    this.semanticLabel,
    this.selected,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.pill)),
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onPressedChanged;
  final bool enabled;
  final double pressScale;
  final double hoverScale;
  final MouseCursor cursor;
  final String? semanticLabel;
  final bool? selected;

  /// Radius of the keyboard focus ring (painted over the child, so it never
  /// changes the item's size).
  final BorderRadius borderRadius;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale =
      AnimationController.unbounded(vsync: this, value: 1);
  bool _hover = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.enabled && widget.onTap != null;

  void _animateTo(double target, Duration duration, Curve curve) {
    _scale.animateTo(target, duration: duration, curve: curve);
  }

  void _press() {
    if (!_enabled) return;
    _pressed = true;
    widget.onPressedChanged?.call(true);
    if (MotionPrefs.gate(context)) return;
    _animateTo(widget.pressScale, Motion.pressDuration, Curves.easeOut);
  }

  void _release({required bool overshoot}) {
    if (!_pressed) return;
    _pressed = false;
    widget.onPressedChanged?.call(false);
    if (MotionPrefs.gate(context)) {
      _scale.value = 1;
      return;
    }
    if (overshoot) {
      _scale.animateWith(
        SpringSimulation(_releaseSpring, _scale.value, 1.0, 0),
      );
    } else {
      _animateTo(1, Motion.springSettle, Curves.easeOut);
    }
    // Keep the hover lift if the pointer is still over the control.
    if (_hover && overshoot) {
      Future<void>.delayed(Motion.springSettle, () {
        if (mounted && !_pressed && _hover) {
          _animateTo(widget.hoverScale, Motion.fast, Motion.outExpo);
        }
      });
    }
  }

  void _setHover(bool value) {
    if (_hover == value) return;
    _hover = value;
    widget.onHoverChanged?.call(value);
    if (MotionPrefs.gate(context) || _pressed) return;
    _animateTo(value ? widget.hoverScale : 1, Motion.fast, Motion.outExpo);
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget body = AnimatedBuilder(
      animation: _scale,
      child: widget.child,
      builder: (context, child) =>
          Transform.scale(scale: _scale.value, child: child),
    );

    body = AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.outExpo,
      foregroundDecoration: _focused
          ? BoxDecoration(
              border: Border.all(color: AppColors.brand, width: 2),
              borderRadius: widget.borderRadius,
            )
          : null,
      child: body,
    );

    body = Semantics(
      button: _enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: body,
    );

    body = FocusableActionDetector(
      enabled: _enabled,
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: body,
    );

    body = MouseRegion(
      cursor: _enabled ? widget.cursor : SystemMouseCursors.basic,
      onEnter: (_) => _setHover(true),
      onExit: (_) {
        _setHover(false);
        // Pointer left while down: cancel the click and settle without a
        // bounce, exactly like a native press that is dragged away.
        if (_pressed) _release(overshoot: false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _press() : null,
        onTapUp: _enabled ? (_) => _release(overshoot: true) : null,
        onTapCancel: _enabled ? () => _release(overshoot: false) : null,
        onTap: _enabled ? widget.onTap : null,
        onLongPress: _enabled ? widget.onLongPress : null,
        child: body,
      ),
    );

    return body;
  }
}

/// A quiet 3D tilt for artwork. Mouse only; no layout change.
class TiltOnHover extends StatefulWidget {
  const TiltOnHover({
    super.key,
    required this.child,
    this.enabled = true,
    this.maxTilt = Motion.tiltMax,
    this.scale = Motion.tiltScale,
  });

  final Widget child;
  final bool enabled;
  final double maxTilt; // degrees
  final double scale;

  @override
  State<TiltOnHover> createState() => _TiltOnHoverState();
}

class _TiltOnHoverState extends State<TiltOnHover> {
  Offset _tilt = Offset.zero;
  bool _hover = false;

  void _aim(Offset localPosition) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final size = box.size;
    if (size.isEmpty) return;
    final nx = ((localPosition.dx / size.width) - .5).clamp(-.5, .5) * 2;
    final ny = ((localPosition.dy / size.height) - .5).clamp(-.5, .5) * 2;
    setState(() {
      _hover = true;
      _tilt = Offset(nx, ny);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || MotionPrefs.gate(context)) return widget.child;

    return MouseRegion(
      onEnter: (event) => _aim(event.localPosition),
      onHover: (event) => _aim(event.localPosition),
      onExit: (_) {
        setState(() {
          _hover = false;
          _tilt = Offset.zero;
        });
      },
      child: TweenAnimationBuilder<Offset>(
        tween: Tween<Offset>(begin: Offset.zero, end: _tilt),
        duration: Motion.tiltDuration,
        curve: Curves.easeOut,
        builder: (context, tilt, child) {
          final rx = tilt.dy * widget.maxTilt * math.pi / 180;
          final ry = -tilt.dx * widget.maxTilt * math.pi / 180;
          final matrix = Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(rx)
            ..rotateY(ry);
          return Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1, end: _hover ? widget.scale : 1),
              duration: Motion.tiltDuration,
              curve: Curves.easeOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: child,
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// The spec's heading reveal: normal [Text] wrapped in a 520 ms fade + 18 px
/// rise with a soft 8 px blur. Delays sequence an eyebrow / title / subtitle.
class RevealFade extends StatelessWidget {
  const RevealFade({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    return Reveal(
      delay: delay,
      duration: Motion.revealFade,
      distance: Motion.revealOffset,
      blur: Motion.revealBlur,
      child: child,
    );
  }
}

/// The first [Motion.maxStaggered] items cascade; the rest start together.
class StaggeredItem extends StatelessWidget {
  const StaggeredItem({
    super.key,
    required this.index,
    required this.child,
    this.replayKey,
  });

  final int index;
  final Widget child;
  final Object? replayKey;

  @override
  Widget build(BuildContext context) {
    final step = math.min(index, Motion.maxStaggered);
    return Reveal(
      delay: Motion.staggerDelay * step,
      duration: Motion.staggerItem,
      distance: Motion.staggerSlidePx,
      replayKey: replayKey ?? index,
      child: child,
    );
  }
}

/// One shared selection highlight that slides between fixed-height nav rows.
///
/// Instead of every tile fading its own background in and out (which reads as
/// two separate highlights), the dark rail draws a single rounded panel
/// behind the rows and animates it from the previous item to the tapped one.
/// The rows themselves only animate their icon/label colours.
///
/// Rows must have a uniform [itemExtent] (including the gap below each row);
/// [highlightHeight] is the visible panel height inside that slot.
class SlidingNavHighlight extends StatelessWidget {
  const SlidingNavHighlight({
    super.key,
    required this.itemCount,
    required this.currentIndex,
    required this.itemExtent,
    required this.itemBuilder,
    this.highlightHeight,
    this.color = const Color(0x17FFFFFF),
    this.border,
    this.borderRadius = AppRadius.field,
  });

  final int itemCount;
  final int currentIndex;
  final double itemExtent;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final double? highlightHeight;
  final Color color;
  final BorderSide? border;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final reduce = MotionPrefs.gate(context);
    return Stack(
      children: [
        AnimatedPositioned(
          duration: reduce ? Duration.zero : Motion.navSlide,
          curve: Motion.baseCurve,
          top: currentIndex * itemExtent,
          left: 0,
          right: 0,
          height: highlightHeight ?? itemExtent,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(borderRadius),
                border: border == null ? null : Border.fromBorderSide(border!),
              ),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < itemCount; i++)
              SizedBox(
                height: itemExtent,
                child: itemBuilder(context, i),
              ),
          ],
        ),
      ],
    );
  }
}

/// A filtered list that never blanks out.
///
/// The previous data stays on screen while a new request is in flight. If the
/// request takes longer than [Motion.slowLoadDelay] the old list dims and a
/// 2 px accent line appears; fast responses skip that entirely. When the new
/// data lands, old and new cross-fade at the same time (10 px rise) and the
/// container height glides to the new size.
///
/// The request guard lives in the Riverpod provider: an [AsyncValue] only
/// publishes its latest state, so a stale response can never replace a newer
/// one. Under reduce motion the cross-fade is a short 120 ms fade with no
/// slide, dim or height animation.
class AnimatedResults<T> extends StatefulWidget {
  const AnimatedResults({
    super.key,
    required this.value,
    required this.builder,
    required this.filtersKey,
    this.firstLoad,
    this.errorBuilder,
    this.identity,
    this.dimOpacity = Motion.resultsDimOpacity,
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;

  /// Active filters / page. Part of the switcher key so identical rebuilds do
  /// not replay the cross-fade.
  final String filtersKey;

  /// First load only (no previous data to keep).
  final WidgetBuilder? firstLoad;

  final Widget Function(BuildContext context, Object error)? errorBuilder;

  /// Stable identity for [T] (defaults to [identityHashCode]).
  final Object Function(T data)? identity;

  final double dimOpacity;

  @override
  State<AnimatedResults<T>> createState() => _AnimatedResultsState<T>();
}

class _AnimatedResultsState<T> extends State<AnimatedResults<T>> {
  T? _shown;
  Object? _error;
  bool _hasData = false;
  bool _dim = false;
  Timer? _dimTimer;

  @override
  void initState() {
    super.initState();
    _absorb(widget.value);
    _scheduleDimIfNeeded();
  }

  @override
  void didUpdateWidget(AnimatedResults<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _absorb(widget.value);
    if (widget.value.isLoading) {
      _scheduleDimIfNeeded();
    } else {
      _cancelDim(notify: false);
    }
  }

  void _absorb(AsyncValue<T> value) {
    if (value.hasValue) {
      _shown = value.requireValue;
      _hasData = true;
      _error = null;
    } else if (value.hasError) {
      _error = value.error;
    }
  }

  void _scheduleDimIfNeeded() {
    if (_dim || _dimTimer != null || !_hasData) return;
    _dimTimer = Timer(Motion.slowLoadDelay, () {
      if (!mounted) return;
      setState(() => _dim = true);
    });
  }

  void _cancelDim({bool notify = true}) {
    _dimTimer?.cancel();
    _dimTimer = null;
    if (_dim) {
      if (notify) {
        setState(() => _dim = false);
      } else {
        _dim = false;
      }
    }
  }

  @override
  void dispose() {
    _dimTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MotionPrefs.gate(context);
    // Reduced motion: skip the dim/progress hold entirely and keep the
    // cross-fade short. The old list still stays until new data lands.
    final dim = _dim && !reduce;
    final shown = _shown;

    if (!_hasData || shown == null) {
      final error = widget.value.error ?? _error;
      if (error != null) {
        return widget.errorBuilder?.call(context, error) ??
            Text(
              error.toString(),
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            );
      }
      return widget.firstLoad?.call(context) ?? const SizedBox.shrink();
    }

    final key = ValueKey<String>(
      "${widget.filtersKey}:"
      "${widget.identity?.call(shown) ?? identityHashCode(shown)}",
    );

    final switcher = AnimatedSwitcher(
      duration: reduce ? const Duration(milliseconds: 120) : Motion.resultsFade,
      switchInCurve: Motion.baseCurve,
      switchOutCurve: Motion.baseCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previous,
          if (current != null) current,
        ],
      ),
      transitionBuilder: (child, animation) {
        if (reduce) return FadeTransition(opacity: animation, child: child);
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final t = animation.value;
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, Motion.resultsSlidePx * (1 - t)),
                child: child,
              ),
            );
          },
        );
      },
      child: KeyedSubtree(
        key: key,
        child: widget.builder(context, shown),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Reserved 2 px slot: showing the progress line never moves the list.
        SizedBox(
          height: 2,
          child: AnimatedOpacity(
            key: const Key("results-progress"),
            opacity: dim ? 1 : 0,
            duration: Motion.resultsDim,
            curve: Curves.easeOut,
            child: Container(color: AppColors.brand),
          ),
        ),
        AnimatedOpacity(
          key: const Key("results-dim"),
          opacity: dim ? widget.dimOpacity : 1,
          duration: Motion.resultsDim,
          curve: Curves.easeOut,
          child: AnimatedSize(
            duration: reduce ? Duration.zero : Motion.resultsSize,
            curve: Motion.baseCurve,
            alignment: Alignment.topCenter,
            child: switcher,
          ),
        ),
      ],
    );
  }
}
