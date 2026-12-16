import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AndroidMediaStoreBridge {
  const AndroidMediaStoreBridge();

  static const MethodChannel _channel = MethodChannel(
    'com.reddy.music/android_media_scanner',
  );

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<List<String>> queryAudioFiles({List<String>? folderPaths}) async {
    if (!isSupported) return const [];
    try {
      final result = await _channel.invokeListMethod<String>(
        'queryAudioFiles',
        {'folderPaths': folderPaths},
      );
      return result ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> discoverMusicFolders() async {
    if (!isSupported) return const [];
    try {
      final result = await _channel.invokeListMethod<String>(
        'discoverMusicFolders',
      );
      return result ?? const [];
    } catch (_) {
      return const [];
    }
  }
}
