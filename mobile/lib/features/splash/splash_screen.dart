import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_colors.dart';
import '../../ui/widgets/brand.dart';

/// Launch screen (Figma "01 · Splash"). Shown while the app reads the saved session;
/// the app moves on once both that and [minimumTime] are done.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const minimumTime = Duration(milliseconds: 2400);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appear = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    final ringsIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.2, 1, curve: Curves.easeOutCubic),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.night,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.night, AppColors.deep, AppColors.night],
              stops: [0, 0.45, 1],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final centerY = box.maxHeight * 0.42;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Glow and rings behind the icon.
                    Positioned(
                      top: centerY - 120,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF14B8A6).withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                    ),
                    for (final (size, opacity) in const [(300.0, 0.10), (220.0, 0.16)])
                      Positioned(
                        top: centerY - size / 2,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.7, end: 1.0).animate(ringsIn),
                          child: FadeTransition(
                            opacity: ringsIn,
                            child: Container(
                              width: size,
                              height: size,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withValues(alpha: opacity)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: centerY - 60,
                      child: FadeTransition(
                        opacity: appear,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.85, end: 1.0).animate(appear),
                          child: const BrandLockup(iconSize: 120, onDark: true, vertical: true),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 40,
                      left: 24,
                      right: 24,
                      child: FadeTransition(
                        opacity: appear,
                        child: Column(
                          children: [
                            _LoaderDots(animation: _loop),
                            const SizedBox(height: 20),
                            Text(
                              'Every rupee, sorted from your SMS',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.75),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.mint),
                                SizedBox(width: 6),
                                Text(
                                  'Private by design · Made in India',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.mint),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Three mint dots; the active one stretches into a pill and moves along.
class _LoaderDots extends AnimatedWidget {
  const _LoaderDots({required Animation<double> animation}) : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final active = (t * 3).floor() % 3;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == active ? 20 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: i == active ? 1 : 0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}
