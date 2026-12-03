import 'package:flutter/material.dart';

/// Official brand logo wordmark extracted from the user's "أثر لا ينقطع" emblem.
class AthrWordmark extends StatelessWidget {
  const AthrWordmark({
    super.key,
    this.compact = false,
    this.onLightBackground = false,
    this.showCrest = true,
  });

  final bool compact;
  final bool onLightBackground;
  final bool showCrest;

  @override
  Widget build(BuildContext context) {
    final height = compact ? (showCrest ? 52.0 : 44.0) : 118.0;
    final logo = Image.asset(
      'assets/logo/athr_logo.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

    return Semantics(
      label: 'أثر لا ينقطع',
      child: onLightBackground
          ? Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 16,
                vertical: compact ? 4 : 8,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF0A2E2B),
                borderRadius: BorderRadius.circular(compact ? 14 : 20),
                border: Border.all(
                  color: const Color(0xFFD6B26B).withValues(alpha: 0.45),
                ),
              ),
              child: logo,
            )
          : logo,
    );
  }
}
