import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Pure-Flutter Signal-Red tachometer pull-to-refresh indicator (`R1`).
///
/// Works seamlessly across Android [ClampingScrollPhysics] (`OverscrollNotification`)
/// and iOS/bouncing [BouncingScrollPhysics] (`ScrollUpdateNotification`), keeping
/// nested horizontal scrollables isolated and guarding against concurrent refreshes.
class TadrenRefreshIndicator extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final double triggerDistance;
  final double indicatorHeight;

  const TadrenRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.triggerDistance = 84.0,
    this.indicatorHeight = 72.0,
  });

  @override
  State<TadrenRefreshIndicator> createState() => _TadrenRefreshIndicatorState();
}

class _TachRefreshValues {
  static const double maxPullMultiplier = 1.35;
}

class _TadrenRefreshIndicatorState extends State<TadrenRefreshIndicator>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final AnimationController _settleCtrl;
  Animation<double>? _settleAnim;

  double _pullDistance = 0.0;
  bool _isRefreshing = false;
  bool _thresholdReached = false;

  double get _maxPull =>
      widget.triggerDistance * _TachRefreshValues.maxPullMultiplier;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _settleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (!mounted || _settleAnim == null) return;
        setState(() {
          _pullDistance = _settleAnim!.value;
        });
      });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _settleCtrl.dispose();
    super.dispose();
  }

  void _animatePullTo(double target) {
    _settleCtrl.stop();
    if ((_pullDistance - target).abs() < 0.5) {
      if (mounted) {
        setState(() => _pullDistance = target);
      }
      return;
    }
    _settleAnim = Tween<double>(begin: _pullDistance, end: target).animate(
      CurvedAnimation(parent: _settleCtrl, curve: Curves.easeOutCubic),
    );
    _settleCtrl.forward(from: 0.0);
  }

  void _updatePull(double nextDistance) {
    final clamped = nextDistance.clamp(0.0, _maxPull);
    if (clamped >= widget.triggerDistance && !_thresholdReached) {
      _thresholdReached = true;
      HapticFeedback.mediumImpact();
    } else if (clamped < widget.triggerDistance * 0.85 && _thresholdReached) {
      _thresholdReached = false;
    }
    if ((clamped - _pullDistance).abs() >= 0.25 || clamped == 0.0) {
      setState(() => _pullDistance = clamped);
    }
  }

  Future<void> _triggerRefresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    _thresholdReached = true;
    _animatePullTo(widget.triggerDistance);

    final disableAnims = MediaQuery.disableAnimationsOf(context);
    if (!disableAnims) {
      _pulseCtrl.repeat(reverse: true);
    } else {
      _pulseCtrl.value = 0.6;
    }
    setState(() {});

    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        _pulseCtrl.stop();
        _isRefreshing = false;
        _thresholdReached = false;
        setState(() {});
        _animatePullTo(0.0);
      }
    }
  }

  void _handleRelease() {
    if (_isRefreshing || _pullDistance <= 0) return;
    if (_pullDistance >= widget.triggerDistance) {
      _triggerRefresh();
    } else {
      _thresholdReached = false;
      _animatePullTo(0.0);
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (_isRefreshing) return false;

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null && _settleCtrl.isAnimating) {
        _settleCtrl.stop();
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      final isTopEdge =
          notification.metrics.pixels <= notification.metrics.minScrollExtent + 0.5;
      if (isTopEdge &&
          notification.overscroll < 0 &&
          notification.dragDetails != null) {
        if (_settleCtrl.isAnimating) _settleCtrl.stop();
        _updatePull(_pullDistance + (-notification.overscroll * 0.65));
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final minExtent = notification.metrics.minScrollExtent;
      if (notification.metrics.pixels < minExtent) {
        if (notification.dragDetails != null) {
          if (_settleCtrl.isAnimating) _settleCtrl.stop();
          _updatePull(minExtent - notification.metrics.pixels);
        } else if (_pullDistance > 0) {
          _handleRelease();
        }
      } else if (_pullDistance > 0 &&
          notification.dragDetails != null &&
          (notification.scrollDelta ?? 0) > 0) {
        _updatePull(_pullDistance - notification.scrollDelta!);
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      _handleRelease();
      return false;
    }

    if (notification is UserScrollNotification &&
        notification.direction == ScrollDirection.idle) {
      _handleRelease();
      return false;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isDark = context.isDarkTheme;
    final double rawProgress =
        (_pullDistance / widget.triggerDistance).clamp(0.0, 1.0);
    final double trayHeight = _isRefreshing
        ? widget.indicatorHeight
        : (rawProgress * widget.indicatorHeight);
    final double dialOpacity =
        _isRefreshing ? 1.0 : (rawProgress * 1.4).clamp(0.0, 1.0);

    return Column(
      children: [
        ClipRect(
          child: SizedBox(
            height: trayHeight,
            width: double.infinity,
            child: trayHeight <= 0.5
                ? const SizedBox.shrink()
                : ColoredBox(
                    color: c.canvasBg,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Opacity(
                          opacity: dialOpacity,
                          child: AnimatedBuilder(
                            animation: _pulseCtrl,
                            builder: (context, _) {
                              final double sweepProgress = _isRefreshing
                                  ? (0.84 + 0.16 * _pulseCtrl.value)
                                  : rawProgress;
                              final String label = _isRefreshing
                                  ? 'SYNCING'
                                  : (rawProgress >= 1.0
                                      ? 'RELEASE'
                                      : 'PULL RPM');
                              final Color labelColor = _isRefreshing
                                  ? c.textPrimary
                                  : (rawProgress >= 1.0
                                      ? c.accentPrimary
                                      : c.textMuted);

                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CustomPaint(
                                      size: const Size(48, 38),
                                      painter: _TachometerRefreshPainter(
                                        progress: sweepProgress,
                                        isRefreshing: _isRefreshing,
                                        accentColor: c.accentPrimary,
                                        trackColor: isDark
                                            ? const Color(0xFF1E1E26)
                                            : const Color(0xFFDCDCD8),
                                        tickMutedColor:
                                            c.textMuted.withOpacity(0.55),
                                        needleColor: isDark
                                            ? Colors.white
                                            : c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      label,
                                      style: AppTextStyles.mono(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.1,
                                        color: labelColor,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        Expanded(
          child: NotificationListener<OverscrollIndicatorNotification>(
            onNotification: (overscroll) {
              if (overscroll.depth == 0 && overscroll.leading) {
                overscroll.disallowIndicator();
              }
              return false;
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScrollNotification,
              child: widget.child,
            ),
          ),
        ),
      ],
    );
  }
}

class _TachometerRefreshPainter extends CustomPainter {
  final double progress;
  final bool isRefreshing;
  final Color accentColor;
  final Color trackColor;
  final Color tickMutedColor;
  final Color needleColor;

  static const double _startDeg = 145.0;
  static const double _totalSweepDeg = 250.0;
  static const double _degToRad = math.pi / 180.0;

  const _TachometerRefreshPainter({
    required this.progress,
    required this.isRefreshing,
    required this.accentColor,
    required this.trackColor,
    required this.tickMutedColor,
    required this.needleColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.56);
    const double radius = 16.5;
    const double startRad = _startDeg * _degToRad;
    const double totalSweepRad = _totalSweepDeg * _degToRad;
    final double clampedProgress = progress.clamp(0.0, 1.0);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background tachometer track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startRad, totalSweepRad, false, trackPaint);

    // 9 radial micro-ticks along 250 deg arc
    for (int i = 0; i < 9; i++) {
      final frac = i / 8.0;
      final angle = startRad + frac * totalSweepRad;
      final isRedlineZone = frac >= 0.70;
      final tickActive = clampedProgress >= frac || (isRefreshing && isRedlineZone);

      final Color tickColor;
      if (isRedlineZone) {
        tickColor = (clampedProgress >= 0.70 || isRefreshing)
            ? accentColor
            : accentColor.withOpacity(0.38);
      } else if (tickActive && clampedProgress > 0.05) {
        tickColor = needleColor.withOpacity(0.8);
      } else {
        tickColor = tickMutedColor;
      }

      final p1 = Offset(
        center.dx + math.cos(angle) * (radius - 3.6),
        center.dy + math.sin(angle) * (radius - 3.6),
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * (radius + 3.2),
        center.dy + math.sin(angle) * (radius + 3.2),
      );
      final tickPaint = Paint()
        ..color = tickColor
        ..strokeWidth = isRedlineZone ? 1.8 : 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Signal-Red clockwise sweep progress arc
    if (clampedProgress > 0.01) {
      final activePaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        startRad,
        totalSweepRad * clampedProgress,
        false,
        activePaint,
      );
    }

    // Crisp needle pointing to active RPM angle
    final needleAngle = startRad + totalSweepRad * clampedProgress;
    final needleEnd = Offset(
      center.dx + math.cos(needleAngle) * (radius - 2.0),
      center.dy + math.sin(needleAngle) * (radius - 2.0),
    );
    final needlePaint = Paint()
      ..color = needleColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, needleEnd, needlePaint);

    // 4dp Signal-Red center cap
    final capPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 4.0, capPaint);
  }

  @override
  bool shouldRepaint(covariant _TachometerRefreshPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isRefreshing != isRefreshing ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.needleColor != needleColor;
  }
}
