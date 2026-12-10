import 'dart:math' as math;

import 'package:flutter/material.dart';

class LulistrackSplashScreen extends StatefulWidget {
  final Widget nextScreen;

  const LulistrackSplashScreen({
    super.key,
    required this.nextScreen,
  });

  @override
  State<LulistrackSplashScreen> createState() => _LulistrackSplashScreenState();
}

class _LulistrackSplashScreenState extends State<LulistrackSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4800),
  )..forward();

  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  )..repeat(reverse: true);

  bool _showNextScreen = false;

  @override
  void initState() {
    super.initState();
    // Keep the existing route transition to avoid competing with auth navigation.
    Future.delayed(const Duration(milliseconds: 5150), () {
      if (!mounted) return;
      setState(() => _showNextScreen = true);
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    super.dispose();
  }

  double _phase(double start, double end, {Curve curve = Curves.easeOutCubic}) {
    final value = ((_intro.value - start) / (end - start))
        .clamp(0.0, 1.0)
        .toDouble();
    return curve.transform(value);
  }

  @override
  Widget build(BuildContext context) {
    if (_showNextScreen) return widget.nextScreen;

    const navy = Color(0xFF0B1530);
    const blue = Color(0xFF213A81);
    const cyan = Color(0xFFB7E7FC);
    const yellow = Color(0xFFF5E17C);

    return Scaffold(
      backgroundColor: navy,
      body: AnimatedBuilder(
        animation: Listenable.merge([_intro, _ambient]),
        builder: (context, _) {
          final safeTop = MediaQuery.paddingOf(context).top;
          final safeBottom = MediaQuery.paddingOf(context).bottom;
          final brandIn = _phase(0.04, 0.34);
          final mapIn = _phase(0.12, 0.42);
          final routeProgress = _phase(0.20, 0.88, curve: Curves.easeInOutCubic);
          final taglineIn = _phase(0.43, 0.66);
          final finish = _phase(0.88, 1.0);
          final breathe = (math.sin(_ambient.value * math.pi) + 1) / 2;

          return Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0B1530), Color(0xFF172B5B), Color(0xFF101D3D)],
                    stops: [0, 0.52, 1],
                  ),
                ),
              ),
              Positioned(
                top: -150,
                right: -100,
                child: IgnorePointer(
                  child: Container(
                    width: 360,
                    height: 360,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          cyan.withValues(alpha: 0.13),
                          cyan.withValues(alpha: 0.035),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: MediaQuery.sizeOf(context).height * 0.37,
                bottom: -20,
                child: Opacity(
                  opacity: mapIn * 0.92,
                  child: CustomPaint(
                    painter: _PremiumRoutePainter(
                      progress: routeProgress,
                      pulse: breathe,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: safeTop + 28,
                left: 28,
                right: 28,
                child: Opacity(
                  opacity: brandIn,
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 22,
                        decoration: BoxDecoration(
                          color: yellow,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'LULISTRACK',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3.2,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: const Color(0xFF75DDB1),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF75DDB1).withValues(alpha: 0.55),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 28,
                right: 28,
                top: MediaQuery.sizeOf(context).height * 0.185,
                child: Opacity(
                  opacity: brandIn,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - brandIn)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(27),
                            boxShadow: [
                              BoxShadow(
                                color: cyan.withValues(alpha: 0.13),
                                blurRadius: 42,
                                spreadRadius: 1,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/icon/lulistrack_icon.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 25),
                        const Text(
                          'LULISTRACK',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.4,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 13),
                        Opacity(
                          opacity: taglineIn,
                          child: const Text(
                            'CADA ENTREGA CUENTA',
                            style: TextStyle(
                              color: yellow,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 30,
                right: 30,
                bottom: safeBottom + 36,
                child: Opacity(
                  opacity: (1 - finish * 0.7).clamp(0.0, 1.0).toDouble(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.near_me_rounded,
                            size: 13,
                            color: cyan.withValues(alpha: 0.9),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'CONECTANDO DESTINOS',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: routeProgress,
                          minHeight: 2,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          valueColor: const AlwaysStoppedAnimation(yellow),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: finish * 0.10,
                    child: const ColoredBox(color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PremiumRoutePainter extends CustomPainter {
  final double progress;
  final double pulse;

  const _PremiumRoutePainter({
    required this.progress,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;

    final roadEdge = Paint()
      ..color = const Color(0xFFB7E7FC).withValues(alpha: 0.045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final roads = <Path>[
      Path()
        ..moveTo(-30, size.height * 0.18)
        ..cubicTo(size.width * 0.22, size.height * 0.04, size.width * 0.55, size.height * 0.28, size.width + 30, size.height * 0.10),
      Path()
        ..moveTo(-30, size.height * 0.56)
        ..cubicTo(size.width * 0.30, size.height * 0.40, size.width * 0.62, size.height * 0.72, size.width + 30, size.height * 0.48),
      Path()
        ..moveTo(size.width * 0.20, -20)
        ..cubicTo(size.width * 0.34, size.height * 0.28, size.width * 0.08, size.height * 0.62, size.width * 0.30, size.height + 25),
      Path()
        ..moveTo(size.width * 0.78, -20)
        ..cubicTo(size.width * 0.60, size.height * 0.30, size.width * 0.94, size.height * 0.60, size.width * 0.76, size.height + 25),
    ];

    for (final road in roads) {
      canvas.drawPath(road, roadPaint);
      canvas.drawPath(road, roadEdge);
    }

    // Discreet city blocks add depth without turning the splash into a fake map UI.
    final blockPaint = Paint()..color = Colors.white.withValues(alpha: 0.025);
    final blocks = [
      Rect.fromLTWH(size.width * 0.04, size.height * 0.28, 34, 20),
      Rect.fromLTWH(size.width * 0.39, size.height * 0.13, 48, 24),
      Rect.fromLTWH(size.width * 0.82, size.height * 0.29, 38, 22),
      Rect.fromLTWH(size.width * 0.48, size.height * 0.60, 42, 24),
      Rect.fromLTWH(size.width * 0.08, size.height * 0.73, 50, 22),
    ];
    for (final rect in blocks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(7)),
        blockPaint,
      );
    }

    final route = Path()
      ..moveTo(size.width * 0.12, size.height * 0.78)
      ..cubicTo(size.width * 0.26, size.height * 0.70, size.width * 0.26, size.height * 0.88, size.width * 0.43, size.height * 0.72)
      ..cubicTo(size.width * 0.58, size.height * 0.58, size.width * 0.46, size.height * 0.42, size.width * 0.65, size.height * 0.39)
      ..cubicTo(size.width * 0.80, size.height * 0.36, size.width * 0.73, size.height * 0.19, size.width * 0.90, size.height * 0.15);

    final metric = route.computeMetrics().first;
    final visible = metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0));
    canvas.drawPath(
      visible,
      Paint()
        ..color = const Color(0xFFB7E7FC).withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      visible,
      Paint()
        ..color = const Color(0xFFF5E17C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    final origin = Offset(size.width * 0.12, size.height * 0.78);
    final destination = Offset(size.width * 0.90, size.height * 0.15);
    _drawWaypoint(canvas, origin, const Color(0xFFB7E7FC), 4.5);
    _drawWaypoint(canvas, destination, const Color(0xFFF5E17C), 5.5);

    final tangent = metric.getTangentForOffset(
      metric.length * progress.clamp(0.0, 1.0),
    );
    if (tangent != null && progress > 0.025 && progress < 0.98) {
      final point = tangent.position;
      canvas.drawCircle(
        point,
        13 + pulse * 4,
        Paint()..color = const Color(0xFFF5E17C).withValues(alpha: 0.08),
      );
      canvas.drawCircle(
        point,
        5.5,
        Paint()
          ..color = const Color(0xFF0B1530)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        point,
        4,
        Paint()..color = const Color(0xFFF5E17C),
      );
    }
  }

  void _drawWaypoint(Canvas canvas, Offset point, Color color, double radius) {
    canvas.drawCircle(
      point,
      radius + 7,
      Paint()..color = color.withValues(alpha: 0.10),
    );
    canvas.drawCircle(point, radius, Paint()..color = color);
    canvas.drawCircle(
      point,
      radius * 0.38,
      Paint()..color = const Color(0xFF0B1530),
    );
  }

  @override
  bool shouldRepaint(covariant _PremiumRoutePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.pulse != pulse;
}
