import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Renders a live Chime video tile inside the Flutter widget tree.
///
/// Uses [AndroidView] on Android and [UiKitView] on iOS, both backed by
/// [DefaultVideoRenderView] in the native plugin. [ExcludeFocus] on Android
/// prevents the system from drawing a focus/highlight ring around the tile.
class ChimeVideoView extends StatelessWidget {
  final int tileId;

  const ChimeVideoView({super.key, required this.tileId});

  static const _viewType = 'com.hipster.chime/videoView';

  @override
  Widget build(BuildContext context) {
    final params = <String, dynamic>{'tileId': tileId};

    if (Platform.isAndroid) {
      return ExcludeFocus(
        child: AndroidView(
          viewType:            _viewType,
          layoutDirection:     TextDirection.ltr,
          creationParams:      params,
          creationParamsCodec: const StandardMessageCodec(),
        ),
      );
    }

    if (Platform.isIOS) {
      return UiKitView(
        viewType:            _viewType,
        layoutDirection:     TextDirection.ltr,
        creationParams:      params,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }

    return const ColoredBox(color: Colors.black);
  }
}
