import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class _MobileYoutubeWebView extends StatefulWidget {
  final String videoId;
  const _MobileYoutubeWebView({required this.videoId});

  @override
  State<_MobileYoutubeWebView> createState() => _MobileYoutubeWebViewState();
}

class _MobileYoutubeWebViewState extends State<_MobileYoutubeWebView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant _MobileYoutubeWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _controller.loadRequest(
        Uri.parse(
          'https://www.youtube.com/embed/${widget.videoId}?autoplay=1&rel=0&playsinline=1',
        ),
      );
    }
  }

  void _initController() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadRequest(
        Uri.parse(
          'https://www.youtube.com/embed/${widget.videoId}?autoplay=1&rel=0&playsinline=1',
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      width: double.infinity,
      child: WebViewWidget(controller: _controller),
    );
  }
}

Widget buildYoutubeEmbed(String videoId) {
  return _MobileYoutubeWebView(videoId: videoId);
}