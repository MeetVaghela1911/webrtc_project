import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/models/user_model.dart';

/// A list tile showing a user with their online/offline status.
class UserTile extends StatelessWidget {
  final UserModel user;
  final VoidCallback onAudioTap;
  final VoidCallback onVideoTap;

  const UserTile({
    super.key,
    required this.user,
    required this.onAudioTap,
    required this.onVideoTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Avatar with status indicator
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: user.online
                            ? AppTheme.primaryColor.withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          user.username.isNotEmpty
                              ? user.username[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: user.online
                                ? AppTheme.colors.colorPrimary
                                : AppTheme.colors.textGray,
                          ),
                        ),
                      ),
                    ),
                const SizedBox(width: 16),

                // Name and status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.username,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: user.online ? AppTheme.colors.textDark : AppTheme.colors.textGray,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.inCall
                            ? 'In a call'
                            : user.online
                                ? 'Online'
                                : 'Offline',
                        style: TextStyle(
                          fontSize: 12,
                          color: user.inCall
                              ? Colors.orange
                              : user.online
                                  ? AppTheme.colors.green
                                  : AppTheme.colors.textGray,
                        ),
                      ),
                    ],
                  ),
                ),

                // Call buttons
                if (user.online && !user.inCall)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: onAudioTap,
                        icon: const Icon(Icons.call),
                        color: AppTheme.callAcceptColor,
                        style: IconButton.styleFrom(
                          backgroundColor:
                              AppTheme.callAcceptColor.withValues(alpha: 0.15),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onVideoTap,
                        icon: const Icon(Icons.videocam),
                        color: AppTheme.callAcceptColor,
                        style: IconButton.styleFrom(
                          backgroundColor:
                              AppTheme.callAcceptColor.withValues(alpha: 0.15),
                        ),
                      ),
                    ],
                  ),

                if (user.inCall)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Busy',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
