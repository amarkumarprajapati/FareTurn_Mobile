import 'dart:math' as math;

import 'package:flutter/material.dart';

class RideLoading extends StatelessWidget {
  const RideLoading({super.key, required this.label, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFFFD56A);
    final dots = MediaQuery.disableAnimationsOf(context)
        ? const Icon(Icons.more_horiz_rounded, size: 24, color: accent)
        : const _LoadingDots(color: accent);
    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Center(
          widthFactor: compact ? 1 : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF152033),
              border: Border.all(color: const Color(0xFF30405C)),
              borderRadius: BorderRadius.circular(compact ? 28 : 24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: compact
                  ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
                  : const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: compact
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        dots,
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            label,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircleAvatar(
                          radius: 27,
                          backgroundColor: Color(0xFF302A24),
                          foregroundColor: accent,
                          child: Icon(Icons.directions_bus_rounded, size: 27),
                        ),
                        const SizedBox(height: 12),
                        Text(label, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        dots,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingDots extends StatefulWidget {
  const _LoadingDots({required this.color});

  final Color color;

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 16,
    child: AnimatedBuilder(
      animation: _motion,
      builder: (context, _) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var dot = 0; dot < 3; dot++)
            Transform.translate(
              offset: Offset(
                0,
                -3 * math.sin((_motion.value - dot / 5) * 2 * math.pi),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: 1 - dot * .18),
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 6),
              ),
            ),
        ],
      ),
    ),
  );
}
