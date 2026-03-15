import 'dart:math';
import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';

/// Full-screen overlay celebration for boundaries (4s and 6s).
/// Shows an animated text blast with particle effects.
class BoundaryCelebration extends StatefulWidget {
  final int runs; // 4 or 6
  final VoidCallback onComplete;

  const BoundaryCelebration({
    super.key,
    required this.runs,
    required this.onComplete,
  });

  @override
  State<BoundaryCelebration> createState() => _BoundaryCelebrationState();
}

class _BoundaryCelebrationState extends State<BoundaryCelebration>
    with TickerProviderStateMixin {
  late AnimationController _mainController;
  late AnimationController _particleController;
  late Animation<double> _scaleAnim;
  late Animation<double> _fadeAnim;
  late Animation<double> _glowAnim;
  late List<_Particle> _particles;
  final _random = Random();

  @override
  void initState() {
    super.initState();

    // Main text animation
    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    // Scale: 0 → 1.3 → 1.0 (bounce in)
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.4), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.4, end: 0.9), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.1), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 1.1, end: 1.0), weight: 25),
    ]).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.6),
    ));

    // Glow pulse
    _glowAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.5), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.5, end: 0.8), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.8, end: 0.0), weight: 30),
    ]).animate(_mainController);

    // Fade out at end
    _fadeAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.75, 1.0),
      ),
    );

    // Particle animation
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    // Generate particles
    _particles = List.generate(24, (_) => _Particle(_random, widget.runs));

    // Start animations
    _mainController.forward();
    _particleController.forward();

    // Auto-dismiss
    _mainController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete();
      }
    });
  }

  @override
  void dispose() {
    _mainController.dispose();
    _particleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFour = widget.runs == 4;
    final primaryColor = isFour
        ? AppColors.neonGreen // Neon green for 4
        : AppColors.wagonWheelSix; // Gold for 6
    final secondaryColor = isFour
        ? AppColors.wagonWheelFour
        : AppColors.coinAmber;
    final label = isFour ? 'FOUR!' : 'SIX!';
    final emoji = isFour ? '🏏' : '💥';

    return AnimatedBuilder(
      animation: Listenable.merge([_mainController, _particleController]),
      builder: (context, _) {
        return Stack(
          children: [
            // Semi-transparent backdrop
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: Colors.black.withOpacity(0.3 * _fadeAnim.value),
                ),
              ),
            ),

            // Particles
            ..._particles.map((p) => _buildParticle(p, primaryColor, secondaryColor)),

            // Center text
            Center(
              child: Opacity(
                opacity: _fadeAnim.value,
                child: Transform.scale(
                  scale: _scaleAnim.value,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Emoji
                      Text(
                        emoji,
                        style: const TextStyle(fontSize: 48),
                      ),
                      const SizedBox(height: 4),
                      // Main text with glow
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 32, vertical: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: primaryColor.withOpacity(0.15),
                          border: Border.all(
                            color: primaryColor.withOpacity(_glowAnim.value * 0.8),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: primaryColor.withOpacity(_glowAnim.value * 0.5),
                              blurRadius: 30,
                              spreadRadius: 8,
                            ),
                          ],
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: primaryColor,
                            fontSize: 52,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 6,
                            shadows: [
                              Shadow(
                                color: primaryColor.withOpacity(_glowAnim.value),
                                blurRadius: 20,
                              ),
                              Shadow(
                                color: Colors.black.withOpacity(0.5),
                                blurRadius: 4,
                                offset: const Offset(2, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildParticle(_Particle p, Color primary, Color secondary) {
    final progress = _particleController.value;
    final x = p.startX + p.velocityX * progress;
    final y = p.startY + p.velocityY * progress + (p.gravity * progress * progress * 200);
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * p.opacity;
    final size = p.size * (1.0 - progress * 0.5);

    return Positioned(
      left: x,
      top: y,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: p.rotation + progress * p.rotationSpeed,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: p.useSecondary ? secondary : primary,
              borderRadius: p.isCircle
                  ? BorderRadius.circular(size / 2)
                  : BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                  color: (p.useSecondary ? secondary : primary)
                      .withOpacity(0.5),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double startX;
  final double startY;
  final double velocityX;
  final double velocityY;
  final double gravity;
  final double size;
  final double opacity;
  final double rotation;
  final double rotationSpeed;
  final bool isCircle;
  final bool useSecondary;

  _Particle(Random r, int runs)
      : startX = 150 + r.nextDouble() * 100, // Center area
        startY = 250 + r.nextDouble() * 100,
        velocityX = (r.nextDouble() - 0.5) * 400,
        velocityY = -150 - r.nextDouble() * 300,
        gravity = 0.5 + r.nextDouble() * 0.5,
        size = 6 + r.nextDouble() * 10,
        opacity = 0.6 + r.nextDouble() * 0.4,
        rotation = r.nextDouble() * 2 * pi,
        rotationSpeed = (r.nextDouble() - 0.5) * 10,
        isCircle = r.nextBool(),
        useSecondary = r.nextBool();
}
