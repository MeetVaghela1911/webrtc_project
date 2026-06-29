import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/models/call_status.dart';

/// A banner showing the current call state (ringing, connecting, etc.).
class CallStateBanner extends StatelessWidget {
  final CallStatus status;

  const CallStateBanner({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final (color, icon) = _getStatusStyle();

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: color.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == CallStatus.connecting ||
                status == CallStatus.joining ||
                status == CallStatus.ringingOutgoing ||
                status == CallStatus.reconnecting)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(icon, size: 18, color: color),
              ),
            Text(
              status.displayLabel,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  (Color, IconData) _getStatusStyle() {
    switch (status) {
      case CallStatus.idle:
        return (Colors.white54, Icons.phone);
      case CallStatus.joining:
        return (AppTheme.secondaryColor, Icons.person_add);
      case CallStatus.ringingOutgoing:
        return (AppTheme.secondaryColor, Icons.ring_volume);
      case CallStatus.ringingIncoming:
        return (AppTheme.primaryColor, Icons.phone_callback);
      case CallStatus.connecting:
        return (Colors.amber, Icons.sync);
      case CallStatus.connected:
        return (AppTheme.onlineColor, Icons.call);
      case CallStatus.reconnecting:
        return (Colors.orange, Icons.sync_problem);
      case CallStatus.failed:
        return (AppTheme.errorColor, Icons.error_outline);
      case CallStatus.ended:
        return (Colors.white54, Icons.call_end);
      case CallStatus.declined:
        return (AppTheme.errorColor, Icons.call_end);
    }
  }
}
