import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';

/// A native-bridge widget that visualizes the current microphone audio level.
///
/// Uses an EventChannel to stream amplitude data from the Android host.
class AudioLevelMeter extends StatefulWidget {
  final bool isMuted;

  const AudioLevelMeter({
    super.key,
    required this.isMuted,
  });

  @override
  State<AudioLevelMeter> createState() => _AudioLevelMeterState();
}

class _AudioLevelMeterState extends State<AudioLevelMeter> {
  static const EventChannel _audioMeterChannel =
      EventChannel('com.meet.webrtc_project/audio_meter');

  double _level = 0.0;

  @override
  void initState() {
    super.initState();
    _startListening();
  }

  void _startListening() {
    _audioMeterChannel.receiveBroadcastStream().listen(
      (dynamic event) {
        if (mounted && event is int) {
          setState(() {
            // Normalize assuming max value around 100
            _level = (event / 100.0).clamp(0.0, 1.0);
          });
        }
      },
      onError: (dynamic error) {
        debugPrint('Audio level stream error: $error');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: widget.isMuted ? 0.05 : _level,
        child: Container(
          decoration: BoxDecoration(
            color: widget.isMuted
                ? Colors.grey
                : (_level > 0.8
                    ? AppTheme.errorColor
                    : _level > 0.5
                        ? Colors.orange
                        : AppTheme.primaryColor),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
