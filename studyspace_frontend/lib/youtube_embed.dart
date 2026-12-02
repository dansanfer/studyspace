import 'package:flutter/widgets.dart';
import 'youtube_embed_stub.dart'
    if (dart.library.js_interop) 'youtube_embed_web.dart'
    if (dart.library.io) 'youtube_embed_mobile.dart';

class YoutubeEmbedPlayer extends StatelessWidget {
  final String videoId;

  const YoutubeEmbedPlayer({super.key, required this.videoId});

  @override
  Widget build(BuildContext context) {
    return buildYoutubeEmbed(videoId);
  }
}