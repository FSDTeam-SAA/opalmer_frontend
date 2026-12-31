import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// The 11-character video ID of a YouTube link, or null for playlists,
/// channels and anything else that cannot be played as one video.
String? youtubeVideoId(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !isYoutubeUrl(url)) return null;
  final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  final id = uri.host.toLowerCase() == 'youtu.be'
      ? parts.firstOrNull
      : parts.length >= 2 &&
            const ['embed', 'shorts', 'live', 'v'].contains(parts.first)
      ? parts[1]
      : uri.queryParameters['v'];
  return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? id : null;
}

/// YouTube refuses to play (error 153) unless the page says which app is
/// embedding it.
const _origin = 'https://com.example.opalmer-education';

String youtubeEmbedHtml(String videoId) =>
    '''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:#000}iframe{border:0;width:100%;height:100%}</style>
</head><body>
<iframe src="https://www.youtube-nocookie.com/embed/$videoId?playsinline=1&rel=0&fs=0"
 title="Video" referrerpolicy="strict-origin-when-cross-origin"
 allow="encrypted-media; picture-in-picture" allowfullscreen></iframe>
</body></html>''';

/// Plays a YouTube video inside the app. Where embedding is impossible the
/// video opens in YouTube instead.
class YoutubePlayer extends StatefulWidget {
  final ResourceLink link;
  const YoutubePlayer({super.key, required this.link});

  @override
  State<YoutubePlayer> createState() => _YoutubePlayerState();
}

class _YoutubePlayerState extends State<YoutubePlayer> {
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    final id = youtubeVideoId(widget.link.url);
    final platform = WebViewPlatform.instance;
    if (id == null || platform == null) return;
    final controller =
        WebViewController.fromPlatformCreationParams(
            platform is WebKitWebViewPlatform
                ? WebKitWebViewControllerCreationParams(
                    allowsInlineMediaPlayback: true,
                  )
                : const PlatformWebViewControllerCreationParams(),
          )
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onNavigationRequest: (request) {
                if (!request.isMainFrame ||
                    request.url.startsWith(_origin) ||
                    request.url.startsWith('about:')) {
                  return NavigationDecision.navigate;
                }
                // Titles and logos lead out of the player: open them outside.
                if (mounted) openResourceLink(context, request.url);
                return NavigationDecision.prevent;
              },
            ),
          );
    controller.loadHtmlString(youtubeEmbedHtml(id), baseUrl: _origin);
    _controller = controller;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return ResourceLinkTile(link: widget.link);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: WebViewWidget(controller: controller),
          ),
        ),
        TextButton.icon(
          onPressed: () => openResourceLink(context, widget.link.url),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: const Text('Open in YouTube'),
        ),
      ],
    );
  }
}
