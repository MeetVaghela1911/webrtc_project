import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

// Handles the native permission popups for camera and mic.
// Essential so we don't crash when trying to access hardware.
class PermissionHelper {
  PermissionHelper._();

  // Fire off requests for mic and (if video is enabled) camera.
  // Returns true only if the user actually clicked "Allow" for everything.
  static Future<bool> requestCallPermissions({
    required bool videoEnabled,
  }) async {
    final permissions = <Permission>[
      Permission.microphone,
      if (videoEnabled) Permission.camera,
    ];

    final statuses = await permissions.request();

    final allGranted = statuses.values.every(
      (status) => status == PermissionStatus.granted,
    );

    return allGranted;
  }

  // Quick check to see if we already have permissions without showing a dialog.
  static Future<Map<Permission, bool>> checkCallPermissions({
    required bool videoEnabled,
  }) async {
    final micStatus = await Permission.microphone.status;
    final camStatus =
        videoEnabled ? await Permission.camera.status : PermissionStatus.granted;

    return {
      Permission.microphone: micStatus == PermissionStatus.granted,
      Permission.camera: camStatus == PermissionStatus.granted,
    };
  }

  // Did the user click "Don't ask again"? If so, we have to send them to settings.
  static Future<bool> isAnyPermanentlyDenied({
    required bool videoEnabled,
  }) async {
    final micPermanent = await Permission.microphone.isPermanentlyDenied;
    final camPermanent =
        videoEnabled ? await Permission.camera.isPermanentlyDenied : false;

    return micPermanent || camPermanent;
  }

  // Pop a friendly dialog explaining why we need permissions if they permanently denied us,
  // and give them a quick button to jump into the system app settings.
  static Future<void> showPermissionDeniedDialog(
    BuildContext context, {
    required List<String> deniedPermissions,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Permissions Required'),
        content: Text(
          'The following permissions are required but have been denied:\n\n'
          '${deniedPermissions.map((p) => '• $p').join('\n')}\n\n'
          'Please open Settings and grant these permissions to continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              openAppSettings();
              Navigator.of(ctx).pop();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  // Android 12+ requires this specific permission just to route audio to bluetooth headsets.
  // Super annoying, but gotta have it.
  static Future<bool> requestBluetoothPermissions() async {
    if (!Platform.isAndroid) return true;

    final status = await Permission.bluetoothConnect.request();
    return status == PermissionStatus.granted;
  }

  // Ask for push notification permission (mostly for Android 13+).
  static Future<bool> requestNotificationPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      return status == PermissionStatus.granted;
    }
    return true;
  }
}
