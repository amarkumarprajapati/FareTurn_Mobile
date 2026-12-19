import 'package:flutter/material.dart';

class RideLoading extends StatelessWidget {
  const RideLoading({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (!MediaQuery.disableAnimationsOf(context))
              const LinearProgressIndicator(),
            for (final height in [112.0, 72.0, 72.0])
              Container(
                height: height,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131C30),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF22304D)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
