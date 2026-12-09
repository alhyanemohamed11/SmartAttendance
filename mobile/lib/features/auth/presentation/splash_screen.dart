import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/zellige.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) context.go('/login');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  Animation<double> _interval(double a, double b, [Curve curve = Curves.easeOut]) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: _interval(0.2, 1),
              child: CustomPaint(
                painter: ZelligePainter(color: AppColors.majorelle.fade(0.07), cell: 58),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(
                  scale: _interval(0, 0.55, Curves.easeOutBack),
                  child: RotationTransition(
                    turns: Tween<double>(begin: -0.125, end: 0).animate(_interval(0, 0.6, Curves.easeOutCubic)),
                    child: const LogoMark(size: 104),
                  ),
                ),
                const SizedBox(height: 28),
                FadeTransition(
                  opacity: _interval(0.35, 0.75),
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero)
                        .animate(_interval(0.35, 0.8, Curves.easeOutCubic)),
                    child: Text('SmartAttendance', style: AppText.display(36)),
                  ),
                ),
                const SizedBox(height: 10),
                FadeTransition(
                  opacity: _interval(0.55, 1),
                  child: Text(
                    'La présence, simplement.',
                    style: AppText.body(16, color: AppColors.inkSoft),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 44,
            child: FadeTransition(
              opacity: _interval(0.6, 1),
              child: Text(
                'FST MARRAKECH · FILIÈRE SIT',
                textAlign: TextAlign.center,
                style: AppText.eyebrow(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
