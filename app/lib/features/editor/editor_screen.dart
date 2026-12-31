import 'dart:async';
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
  EditorScreenState createState() => EditorScreenState();
}

class EditorScreenState extends State<EditorScreen> {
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

  Future<Map<String, String>> exportProjectFiles() async {
    if (!_pageReady) throw StateError('Editor is not ready to export project files.');
    final raw = await _controller.runJavaScriptReturningResult(
      'JSON.stringify(window.PluseEditor?.exportProject?.() ?? null);',
    );
    Object? decoded = raw;
    // WebView implementations differ: Android may return JSON text, while
    // other platforms can return an already-decoded object or nested JSON text.
    for (var depth = 0; decoded is String && depth < 3; depth++) {
      try {
        decoded = jsonDecode(decoded);
      } on FormatException {
        break;
      }
    }
    if (decoded is Map && decoded['files'] is String) {
      try {
        decoded = {...decoded, 'files': jsonDecode(decoded['files'] as String)};
      } on FormatException {
        // The shape check below reports an actionable error.
      }
    }
    if (decoded is! Map || decoded['files'] is! Map) {
      final shape = decoded is Map ? decoded.keys.join(', ') : decoded.runtimeType;
      throw StateError('Editor export response is invalid ($shape). Reopen Code and retry Run.');
    }
    final result = <String, String>{};
    for (final entry in (decoded['files'] as Map).entries) {
      if (entry.key is String && entry.value is String) {
        result[entry.key as String] = entry.value as String;
      }
    }
    if (!result.containsKey('main.lua')) {
      throw StateError('The project has no main.lua entry file.');
    }
    return result;
  }

  void blurInput() {
    if (!_pageReady) return;
    unawaited(
      _controller
          .runJavaScript(
            "window.__pluseCm?.blur(); "
            "document.querySelector('.app-shell')?.classList.remove('typing-mode');",
          )
          .catchError((Object _) {}),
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
