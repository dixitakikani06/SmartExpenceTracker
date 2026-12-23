import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Animated launch screen. Shown while the app reads the saved session;
/// the app moves on once both that and [minimumTime] are done.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// How long the animation needs to play out.
  static const minimumTime = Duration(milliseconds: 2600);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  static const _accent = Color(0xFF26A69A);

  // Background reveal
  late final AnimationController _bg =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _bgOpacity = CurvedAnimation(parent: _bg, curve: Curves.easeOut);

  // Logo entrance: scale 0.85 → 1.0 and fade in
  late final AnimationController _logo =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final Animation<double> _logoScale =
      Tween(begin: 0.85, end: 1.0).animate(CurvedAnimation(parent: _logo, curve: Curves.easeOutCubic));
  late final Animation<double> _logoOpacity = CurvedAnimation(
    parent: _logo,
    curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
  );

  // Two rings, one after the other
  late final AnimationController _rings =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  // Breathing glow behind the logo (loops)
  late final AnimationController _glow =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  // Light sweep across the logo and title
  late final AnimationController _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    _play();
  }

  Future<void> _play() async {
    _bg.forward();
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    _logo.forward();
    _rings.forward();
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    _glow.repeat(reverse: true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _shimmer.forward();
  }

  @override
  void dispose() {
    _bg.dispose();
    _logo.dispose();
    _rings.dispose();
    _glow.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  double _interval(double t, double begin, double end) =>
      Curves.easeOutCubic.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

  Widget _ring(double size, double progress, double maxOpacity) => Transform.scale(
        scale: 0.7 + 0.3 * progress,
        child: Opacity(
          opacity: maxOpacity * progress,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 0.6),
            ),
          ),
        ),
      );

  Widget _withShimmer(Widget child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) {
          final x = _shimmer.value * 3 - 1;
          return LinearGradient(
            begin: Alignment(x - 0.5, -0.3),
            end: Alignment(x + 0.5, 0.3),
            colors: const [Colors.white, Color(0xFFB2DFDB), Colors.white],
          ).createShader(bounds);
        },
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF02201D),
      body: AnimatedBuilder(
        animation: Listenable.merge([_bg, _logo, _rings, _glow, _shimmer]),
        builder: (context, _) {
          final glow = Curves.easeInOut.transform(_glow.value);
          return Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: _bgOpacity.value,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -0.15),
                      radius: 1.2,
                      colors: [Color(0xFF00695C), Color(0xFF004D40), Color(0xFF02201D)],
                      stops: [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 260,
                      height: 260,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          _ring(250, _interval(_rings.value, 0.3, 1.0), 0.10),
                          _ring(190, _interval(_rings.value, 0.0, 0.6), 0.18),
                          Transform.scale(
                            scale: 0.95 + 0.15 * glow,
                            child: Opacity(
                              opacity: 0.15 + 0.15 * glow,
                              child: Container(
                                width: 150,
                                height: 150,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(color: _accent, blurRadius: 90, spreadRadius: 30)],
                                ),
                              ),
                            ),
                          ),
                          Transform.scale(
                            scale: _logoScale.value,
                            child: Opacity(
                              opacity: _logoOpacity.value,
                              child: _withShimmer(
                                const Icon(Icons.account_balance_wallet_rounded, size: 96),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Opacity(
                      opacity: _logoOpacity.value,
                      child: Column(
                        children: [
                          _withShimmer(Text(
                            'Expense Tracker',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          )),
                          const SizedBox(height: 6),
                          Text(
                            'Every rupee, sorted from your SMS',
                            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 50,
                left: 60,
                right: 60,
                child: Opacity(
                  opacity: _logoOpacity.value * 0.25,
                  child: Container(
                    height: 0.6,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Colors.transparent, _accent, Colors.transparent]),
                    ),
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
