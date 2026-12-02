import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_theme.dart';

class StudySpaceSplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const StudySpaceSplashScreen({super.key, required this.onFinished});

  @override
  State<StudySpaceSplashScreen> createState() => _StudySpaceSplashScreenState();
}

class _StudySpaceSplashScreenState extends State<StudySpaceSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _concluido = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();

    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_concluido) {
        _concluido = true;
        widget.onFinished();
      }
    });
  }

  void _pular() {
    if (_concluido) return;
    _concluido = true;
    _ctrl.stop();
    widget.onFinished();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF14231E),
      body: GestureDetector(
        onTap: _pular,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            Center(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  final t = Curves.easeOutCubic.transform(_ctrl.value);
                  final angle = _ctrl.value * math.pi * 1.35;
                  const radius = 64.0;

                  final orbitItems = [
                    (Icons.coffee_maker_rounded, const Color(0xFFE3A06C), 0.0),
                    (
                      Icons.menu_book_rounded,
                      const Color(0xFF8BB8A2),
                      (2 * math.pi) / 3
                    ),
                    (
                      Icons.local_cafe_rounded,
                      const Color(0xFFD5B4E8),
                      (4 * math.pi) / 3
                    ),
                  ];

                  return Opacity(
                    opacity: (t * 1.25).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.88 + (0.12 * t),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 176,
                            height: 176,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: radius * 2,
                                  height: radius * 2,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.16),
                                      width: 1.2,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 74,
                                  height: 74,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF6F472B),
                                        Color(0xFF3B2212)
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFE3A06C)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 20,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.coffee_rounded,
                                    color: Color(0xFFF6EFE4),
                                    size: 34,
                                  ),
                                ),
                                ...orbitItems.map((item) {
                                  final a = angle + item.$3;
                                  final dx = math.cos(a) * radius;
                                  final dy = math.sin(a) * radius * 0.62;
                                  return Transform.translate(
                                    offset: Offset(dx, dy),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1F352E),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: item.$2.withValues(alpha: 0.8),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Icon(item.$1,
                                          color: item.$2, size: 17),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'StudySpace',
                            style: AppTypography.serifTitle(
                              size: 28,
                              color: AppColors.textLight,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'FOCO · CAFÉ · ÓRBITA',
                            style: AppTypography.eyebrow(
                              color: AppColors.textMutedLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              bottom: 28,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  'Toque para avançar',
                  style: AppTypography.body(
                    size: 11,
                    color: AppColors.textMutedLight.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}