import 'package:flutter/material.dart';

import '../screens/colors.dart';

// Full-screen dark page used when the person cannot continue: under 18, or
// suspended. A pink badge with an icon pulses softly, the text slides in.
class BlockedPage extends StatefulWidget {
  final IconData icon;
  final String title;
  final String message;
  final List<Widget> children; // shown under the message

  const BlockedPage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.children = const [],
  });

  @override
  State<BlockedPage> createState() => _BlockedPageState();
}

class _BlockedPageState extends State<BlockedPage>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..forward();
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryPink.withValues(alpha: opacity),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badgeScale = CurvedAnimation(
        parent: _intro,
        curve: const Interval(0, 0.6, curve: Curves.elasticOut));
    final textFade = CurvedAnimation(
        parent: _intro, curve: const Interval(0.35, 1, curve: Curves.easeOut));
    final textSlide = Tween<Offset>(
            begin: const Offset(0, 0.12), end: Offset.zero)
        .animate(textFade);

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2A1322), AppColors.darkBackground],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: badgeScale,
                      child: SizedBox(
                        width: 220,
                        height: 220,
                        child: AnimatedBuilder(
                          animation: _pulse,
                          builder: (context, child) {
                            final t = Curves.easeInOut.transform(
                                (_pulse.value < 0.5
                                        ? _pulse.value
                                        : 1 - _pulse.value) *
                                    2);
                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.scale(
                                    scale: 1 + 0.05 * t,
                                    child: _ring(220, 0.10)),
                                Transform.scale(
                                    scale: 1 + 0.03 * t,
                                    child: _ring(170, 0.16)),
                                child!,
                              ],
                            );
                          },
                          child: Container(
                            width: 132,
                            height: 132,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.primaryPink,
                                  AppColors.deepPink,
                                ],
                              ),
                            ),
                            child: Icon(widget.icon,
                                color: Colors.white, size: 66),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeTransition(
                      opacity: textFade,
                      child: SlideTransition(
                        position: textSlide,
                        child: Column(
                          children: [
                            Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              widget.message,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 16,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 28),
                            ...widget.children,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
