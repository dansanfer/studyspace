import 'dart:ui_web' as ui_web;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

final Set<String> _registeredViewTypes = {};

Widget buildYoutubeEmbed(String videoId) {
  final viewType = 'yt-embed-$videoId';

  if (!_registeredViewTypes.contains(viewType)) {
    _registeredViewTypes.add(viewType);
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src =
            'https://www.youtube.com/embed/$videoId?autoplay=1&rel=0&enablejsapi=1'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..referrerPolicy = 'strict-origin-when-cross-origin'
        ..allow =
            'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share';
      return iframe;
    });
  }

  return SizedBox(
    height: 180,
    width: double.infinity,
    child: HtmlElementView(viewType: viewType),
  );
}