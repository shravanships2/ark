import 'dart:async';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Build 16 (F3, solution section 16): Arka in Android's Share list. A location shared from Google Maps or
/// WhatsApp arrives as text (a link, a plus code or coordinates); [onText] gets it, whether Arka was open or
/// was started by the share. Android only: the caller checks the platform. tool/platforms.sh adds the
/// manifest's SEND filter and lets the plugin's Java and Kotlin targets differ.
StreamSubscription<void> listenForShares(void Function(String text) onText) {
  void take(List<SharedMediaFile> files) {
    for (final f in files) {
      final text = f.type == SharedMediaType.text || f.type == SharedMediaType.url ? f.path : '';
      if (text.trim().isNotEmpty) {
        onText(text);
        break;
      }
    }
  }

  ReceiveSharingIntent.instance.getInitialMedia().then((files) {
    take(files);
    ReceiveSharingIntent.instance.reset();
  }).catchError((Object _) {});
  return ReceiveSharingIntent.instance.getMediaStream().listen(take, onError: (Object _) {});
}
