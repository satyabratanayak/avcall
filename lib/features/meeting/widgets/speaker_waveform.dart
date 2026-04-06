import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Animated multi-bar audio waveform indicator.
///
/// Shows an organic, multi-frequency waveform animation when [speaking] is
/// true; renders nothing when false. Pass [large] = true for the remote
/// full-screen tile and [large] = false for the local PiP tile.
class SpeakerWaveform extends StatefulWidget {
  final bool large;

  const SpeakerWaveform({super.key, this.large = true});

  @override
  State<SpeakerWaveform> createState() => _SpeakerWaveformState();
}

class _SpeakerWaveformState extends State<SpeakerWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  // Phase offsets, frequency multipliers, amplitude multipliers per bar.
  // Two interleaved sine waves give an organic, non-repeating appearance.
  static const _phases = [0.00, 0.18, 0.36, 0.54, 0.72, 0.09, 0.27, 0.45, 0.63];
  static const _freqs  = [1.00, 1.40, 0.80, 1.20, 0.70, 1.10, 0.90, 1.30, 0.60];
  static const _amps   = [1.00, 0.75, 0.90, 0.65, 0.85, 1.00, 0.70, 0.80, 0.60];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final large  = widget.large;
    final barW   = large ? 3.0  : 2.0;
    final minH   = large ? 3.0  : 2.0;
    final maxH   = large ? 22.0 : 11.0;
    final margin = large ? 2.0  : 1.5;
    final bars   = large ? 9    : 7;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(bars, (i) {
            final phase = _phases[i % _phases.length];
            final freq  = _freqs [i % _freqs.length];
            final amp   = _amps  [i % _amps.length];
            final t     = _ctrl.value;

            // Mix two sine waves for organic variation
            final v1 = (math.sin((t + phase) * 2 * math.pi * freq) + 1) / 2;
            final v2 = (math.sin((t + phase + 0.5) * 2 * math.pi * freq * 1.7) + 1) / 2;
            final h  = minH + (maxH - minH) * amp * (v1 * 0.65 + v2 * 0.35);

            return Container(
              width:  barW,
              height: h,
              margin: EdgeInsets.symmetric(horizontal: margin),
              decoration: BoxDecoration(
                color:        HipsterColors.stateConnected.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
