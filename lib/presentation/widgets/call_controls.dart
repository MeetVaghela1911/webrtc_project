import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Bottom bar of in-call controls.
class CallControls extends StatelessWidget {
  final bool isMuted;
  final bool isCameraOff;
  final bool isSpeakerOn;
  final bool hasVideo;
  final int unreadMessagesCount;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleCamera;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onSwitchCamera;
  final VoidCallback onEndCall;
  final VoidCallback onToggleChat;

  const CallControls({
    super.key,
    required this.isMuted,
    required this.isCameraOff,
    required this.isSpeakerOn,
    this.hasVideo = true,
    this.unreadMessagesCount = 0,
    required this.onToggleMute,
    required this.onToggleCamera,
    required this.onToggleSpeaker,
    required this.onSwitchCamera,
    required this.onEndCall,
    required this.onToggleChat,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: hasVideo ? BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.8),
            Colors.transparent,
          ],
        ),
      ) : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ControlButton(
            icon: isMuted ? Icons.mic_off : Icons.mic,
            isActive: !isMuted,
            label: isMuted ? 'Unmute' : 'Mute',
            hasVideo: hasVideo,
            onTap: onToggleMute,
          ),
          if (hasVideo) ...[
            _ControlButton(
              icon: isCameraOff ? Icons.videocam_off : Icons.videocam,
              isActive: !isCameraOff,
              label: isCameraOff ? 'Camera Off' : 'Camera On',
              hasVideo: hasVideo,
              onTap: onToggleCamera,
            ),
            _ControlButton(
              icon: Icons.cameraswitch,
              isActive: true,
              label: 'Flip',
              hasVideo: hasVideo,
              onTap: onSwitchCamera,
            ),
          ],
          if (!hasVideo)
            _ControlButton(
              icon: isSpeakerOn ? Icons.volume_up : Icons.earbuds,
              isActive: isSpeakerOn,
              label: isSpeakerOn ? 'Speaker' : 'Earpiece',
              hasVideo: hasVideo,
              onTap: onToggleSpeaker,
            ),
          _ControlButton(
            icon: Icons.chat_bubble_outline,
            isActive: true,
            label: 'Chat',
            unreadCount: unreadMessagesCount,
            hasVideo: hasVideo,
            onTap: onToggleChat,
          ),
          // End call button (red, larger)
          GestureDetector(
            onTap: onEndCall,
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppTheme.callDeclineColor,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.call_end,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final String label;
  final int unreadCount;
  final bool hasVideo;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    required this.isActive,
    required this.label,
    this.unreadCount = 0,
    required this.hasVideo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isActive
                      ? (hasVideo ? Colors.white.withValues(alpha: 0.15) : AppTheme.colors.cardDark)
                      : AppTheme.errorColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  boxShadow: hasVideo || !isActive ? null : [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2))
                  ],
                ),
                child: Icon(
                  icon,
                  color: isActive ? (hasVideo ? Colors.white : AppTheme.colors.textDark) : AppTheme.errorColor,
                  size: 22,
                ),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppTheme.errorColor,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadCount > 9 ? '9+' : unreadCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: hasVideo ? Colors.white.withValues(alpha: 0.7) : AppTheme.colors.textGray,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
