import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../theme/tokyo_night.dart';

/// Lua editor screen hosting CodeMirror 6 / Tokyo Night WebView bundle.
class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.activeFile,
    required this.onRunPressed,
  });

  final String activeFile;
  final VoidCallback onRunPressed;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final WebViewController _controller;
  static const _quickTokens = [
    'local ',
    'function ',
    'end',
    'love.',
    'return ',
    '()',
    '{}',
    '  ',
  ];

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(TokyoNightColors.bg)
      ..loadFlutterAsset('assets/editor/index.html');
  }

  void _insertToken(String token) {
    final escaped = token.replaceAll("'", "\\'");
    _controller.runJavaScript("window.PluseEditor?.insert('$escaped');");
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: WebViewWidget(controller: _controller)),
        Container(
          height: 42,
          decoration: const BoxDecoration(
            color: TokyoNightColors.surface,
            border: Border(top: BorderSide(color: TokyoNightColors.border)),
          ),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            itemCount: _quickTokens.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final token = _quickTokens[idx];
              return ActionChip(
                onPressed: () => _insertToken(token),
                backgroundColor: TokyoNightColors.surfaceElevated,
                side: const BorderSide(color: TokyoNightColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                label: Text(
                  token == '  ' ? 'TAB' : token.trim(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: TokyoNightColors.cyan,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
