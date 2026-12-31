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
    this.onWorkspaceChanged,
    this.onProjectsChanged,
  });

  final String activeFile;
  final ValueChanged<String> onActiveFileChanged;
  final VoidCallback? onWorkspaceChanged;
  final VoidCallback? onProjectsChanged;

  @override
  EditorScreenState createState() => EditorScreenState();
}

class EditorScreenState extends State<EditorScreen> {
  late final WebViewController _controller;
  bool _pageReady = false;
  final Completer<void> _ready = Completer<void>();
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
            _markReady();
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

  void _markReady() {
    _pageReady = true;
    if (_ready.isCompleted) return;
    _ready.complete();
    _openedFile = null;
    _syncActiveFile(_desiredFile);
    if (mounted) setState(() {});
  }

  Future<Object?> _evaluateJson(String expression) async {
    await _ready.future.timeout(const Duration(seconds: 12));
    final raw = await _controller.runJavaScriptReturningResult(expression);
    Object? decoded = raw;
    for (var depth = 0; decoded is String && depth < 3; depth++) {
      try {
        decoded = jsonDecode(decoded);
      } on FormatException {
        break;
      }
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _workspaceCommand(String expression) async {
    final decoded = await _evaluateJson('JSON.stringify($expression);');
    if (decoded is! Map) throw StateError('Editor trả về kết quả workspace không hợp lệ.');
    final result = Map<String, dynamic>.from(decoded);
    if (result['ok'] != true) {
      throw StateError(result['error']?.toString() ?? 'Không thể cập nhật workspace.');
    }
    return result;
  }

  Future<Map<String, List<String>>> loadWorkspaceIndex() async {
    final decoded = await _evaluateJson('JSON.stringify(window.PluseEditor?.listWorkspace?.() ?? null);');
    if (decoded is! Map) throw StateError('Không đọc được danh sách file của project.');
    List<String> strings(Object? value) => value is List ? value.whereType<String>().toList() : const [];
    return {'files': strings(decoded['files']), 'folders': strings(decoded['folders'])};
  }

  Future<void> createFile(String path, [String content = '']) async {
    await _workspaceCommand('window.PluseEditor?.createFile(${jsonEncode(path)}, ${jsonEncode(content)})');
  }

  Future<void> createFolder(String path) async {
    await _workspaceCommand('window.PluseEditor?.createFolder(${jsonEncode(path)})');
  }

  Future<void> deletePath(String path, [bool force = false]) async {
    await _workspaceCommand('window.PluseEditor?.deletePath(${jsonEncode(path)}, ${force ? 'true' : 'false'})');
  }

  Future<void> renamePath(String oldPath, String newPath, [bool force = false]) async {
    await _workspaceCommand(
      'window.PluseEditor?.renamePath(${jsonEncode(oldPath)}, ${jsonEncode(newPath)}, ${force ? 'true' : 'false'})',
    );
  }

  Future<void> duplicatePath(String sourcePath, String destinationPath) async {
    await _workspaceCommand(
      'window.PluseEditor?.duplicatePath(${jsonEncode(sourcePath)}, ${jsonEncode(destinationPath)})',
    );
  }

  Future<void> replaceWorkspace(Map<String, String> files, [List<String> folders = const []]) async {
    await _workspaceCommand(
      'window.PluseEditor?.replaceWorkspace(${jsonEncode(files)}, ${jsonEncode(folders)})',
    );
  }

  Future<void> mergeWorkspace(Map<String, String> files, [List<String> folders = const []]) async {
    await _workspaceCommand(
      'window.PluseEditor?.mergeWorkspace(${jsonEncode(files)}, ${jsonEncode(folders)})',
    );
  }

  Future<void> resetWorkspace() async {
    await _workspaceCommand('window.PluseEditor?.resetWorkspace?.() ?? {ok: false, error: "Editor chưa sẵn sàng."}');
  }

  Future<Map<String, dynamic>> listProjects() async {
    final decoded = await _evaluateJson('JSON.stringify(window.PluseEditor?.listProjects?.() ?? null);');
    if (decoded is! Map) throw StateError('Không đọc được danh sách project.');
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> createProject(String name) async {
    await _workspaceCommand('window.PluseEditor?.createProject(${jsonEncode(name)})');
  }

  Future<void> switchProject(String id) async {
    await _workspaceCommand('window.PluseEditor?.switchProject(${jsonEncode(id)})');
  }

  Future<void> renameProject(String id, String name) async {
    await _workspaceCommand('window.PluseEditor?.renameProject(${jsonEncode(id)}, ${jsonEncode(name)})');
  }

  Future<void> deleteProject(String id) async {
    await _workspaceCommand('window.PluseEditor?.deleteProject(${jsonEncode(id)})');
  }

  Future<Map<String, String>> exportProjectFiles() async {
    return (await exportProjectSnapshot())['files'] as Map<String, String>;
  }

  Future<Map<String, dynamic>> exportProjectSnapshot() async {
    final decoded = await _evaluateJson(
      'JSON.stringify(window.PluseEditor?.exportProject?.() ?? null);',
    );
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
    final rawFolders = decoded['folders'];
    return {
      'files': result,
      'folders': rawFolders is List ? rawFolders.whereType<String>().toList() : <String>[],
    };
  }

  Future<Map<String, String>> exportActiveFile() async {
    final decoded = await _evaluateJson('JSON.stringify(window.PluseEditor?.getDocument?.() ?? null);');
    if (decoded is! Map || decoded['path'] is! String || decoded['content'] is! String) {
      throw StateError('Không đọc được file đang mở.');
    }
    return {'path': decoded['path'] as String, 'content': decoded['content'] as String};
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
        _markReady();
        return;
      }
      if (type == 'workspace') {
        widget.onWorkspaceChanged?.call();
        return;
      }
      if (type == 'project') {
        widget.onProjectsChanged?.call();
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
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controller),
        if (!_pageReady)
          const ColoredBox(
            color: TokyoNightColors.bg,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(height: 10),
                  Text('Đang mở Lua editor…', style: TextStyle(fontSize: 12, color: TokyoNightColors.fgMuted)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
