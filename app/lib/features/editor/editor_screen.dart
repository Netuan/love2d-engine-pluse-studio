import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../theme/tokyo_night.dart';

/// Lua editor screen hosting the embedded Tokyo Night editor WebView.
///
/// In embedded mode the HTML bundle hides its own top bar, bottom navigation and
/// file manager: Flutter owns project chrome, the WebView only renders the code
/// editor (file tabs, editor surface, status bar, quick bar).
class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.activeFile,
    required this.onActiveFileChanged,
  });

  final String activeFile;
  final ValueChanged<String> onActiveFileChanged;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final WebViewController _controller;
  bool _pageReady = false;
  late String _desiredFile;
  String? _openedFile;

  @override
  void initState() {
    super.initState();
    _desiredFile = widget.activeFile;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(TokyoNightColors.bg)
      ..addJavaScriptChannel('PluseHost', onMessageReceived: _onHostMessage)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _pageReady = true;
            _openedFile = null;
            _syncActiveFile(_desiredFile);
          },
        ),
      )
      ..loadFlutterAsset('assets/editor/index.html');
  }

  @override
  void didUpdateWidget(covariant EditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeFile != widget.activeFile) {
      _desiredFile = widget.activeFile;
      _syncActiveFile(widget.activeFile);
    }
  }

  void _syncActiveFile(String path) {
    if (!_pageReady || _openedFile == path) return;
    _openedFile = path;
    final arg = jsonEncode(path);
    _controller.runJavaScript(
      'window.PluseEditor && window.PluseEditor.openFile($arg);',
    );
  }

  void _onHostMessage(JavaScriptMessage message) {
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map) return;
      final type = decoded['type'];
      if (type == 'ready') {
        _pageReady = true;
        _openedFile = null;
        _syncActiveFile(_desiredFile);
        return;
      }
      if (type != 'file') return;
      final payload = decoded['payload'];
      if (payload is! Map) return;
      final path = payload['path'];
      if (path is! String || path.isEmpty) return;
      _desiredFile = path;
      _openedFile = path;
      if (path != widget.activeFile) {
        widget.onActiveFileChanged(path);
      }
    } catch (_) {
      // Ignore malformed/foreign host messages.
    }
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
