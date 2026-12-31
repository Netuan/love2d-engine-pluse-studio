import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/chat/ai_chat_screen.dart';
import 'features/editor/editor_screen.dart';
import 'features/presence/presence_badge.dart';
import 'features/projects/projects_screen.dart';
import 'features/runner/runner_screen.dart';
import 'features/settings/settings_screen.dart';
import 'services/workspace/workspace_transfer.dart';
import 'theme/tokyo_night.dart';

class PluseStudioApp extends StatelessWidget {
  const PluseStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pluse Studio',
      debugShowCheckedModeBanner: false,
      theme: buildTokyoNightTheme(),
      home: const PortraitWorkspaceShell(),
    );
  }
}

class PortraitWorkspaceShell extends StatefulWidget {
  const PortraitWorkspaceShell({super.key});

  @override
  State<PortraitWorkspaceShell> createState() => _PortraitWorkspaceShellState();
}

class _PortraitWorkspaceShellState extends State<PortraitWorkspaceShell> {
  final GlobalKey<EditorScreenState> _editorKey = GlobalKey<EditorScreenState>();
  int _index = 1; // Default to Code tab for fast IDE flow.
  int _workspaceVersion = 0;
  String _activeFile = 'main.lua';
  String _projectName = 'pluse-starter';
  final WorkspaceTransfer _workspaceTransfer = WorkspaceTransfer();

  void _selectTab(int index) {
    if (_index != index) {
      _dismissKeyboard();
    }
    setState(() => _index = index);
  }

  void _dismissKeyboard() {
    _editorKey.currentState?.blurInput();
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  }

  void _openFile(String filePath) {
    _dismissKeyboard();
    setState(() {
      _activeFile = filePath;
      _index = 1;
    });
  }

  void _onEditorFileChanged(String filePath) {
    if (filePath == _activeFile) return;
    setState(() => _activeFile = filePath);
  }

  void _runProject() {
    _selectTab(2);
  }

  void _workspaceMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _importFiles() async {
    try {
      final imported = await _workspaceTransfer.importWorkspace();
      if (imported == null) return;
      await _editorKey.currentState?.mergeWorkspace(imported.files, imported.folders);
      _workspaceMessage('Đã nhập ${imported.files.length} file vào project.');
    } catch (error) {
      _workspaceMessage('Nhập file thất bại: $error');
    }
  }

  Future<void> _importProject() async {
    try {
      final imported = await _workspaceTransfer.importWorkspace(projectOnly: true);
      if (imported == null) return;
      if (!mounted) return;
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Thay project hiện tại?'),
          content: Text('Project "${imported.projectName}" có ${imported.files.length} file. Workspace hiện tại sẽ được thay thế.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Nhập project')),
          ],
        ),
      );
      if (replace != true || !mounted) return;
      await _editorKey.currentState?.replaceWorkspace(imported.files, imported.folders);
      setState(() => _projectName = imported.projectName);
      _workspaceMessage('Đã nhập project ${imported.projectName}.');
    } catch (error) {
      _workspaceMessage('Nhập project thất bại: $error');
    }
  }

  Future<void> _exportProject(String format) async {
    try {
      final snapshot = await _editorKey.currentState?.exportProjectSnapshot();
      if (snapshot == null) throw StateError('Editor chưa sẵn sàng.');
      final name = await _workspaceTransfer.exportProject(
        files: snapshot['files'] as Map<String, String>,
        folders: snapshot['folders'] as List<String>,
        projectName: _projectName,
        format: format,
      );
      if (name != null) _workspaceMessage('Đã xuất $name.');
    } catch (error) {
      _workspaceMessage('Xuất project thất bại: $error');
    }
  }

  Future<void> _exportActiveFile() async {
    try {
      final file = await _editorKey.currentState?.exportActiveFile();
      if (file == null) throw StateError('Editor chưa sẵn sàng.');
      final name = await _workspaceTransfer.exportFile(
        filename: file['path']!,
        content: file['content']!,
      );
      if (name != null) _workspaceMessage('Đã xuất $name.');
    } catch (error) {
      _workspaceMessage('Xuất file thất bại: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      ProjectsScreen(
        activeProject: _projectName,
        activeFile: _activeFile,
        workspaceVersion: _workspaceVersion,
        onOpenFile: _openFile,
        loadWorkspaceIndex: () => _editorKey.currentState?.loadWorkspaceIndex() ??
            Future<Map<String, List<String>>>.error(StateError('Editor is not mounted.')),
        onCreateFile: (path) => _editorKey.currentState?.createFile(path) ??
            Future<void>.error(StateError('Editor is not mounted.')),
        onCreateFolder: (path) => _editorKey.currentState?.createFolder(path) ??
            Future<void>.error(StateError('Editor is not mounted.')),
        onDeletePath: (path, [force = false]) => _editorKey.currentState?.deletePath(path, force) ??
            Future<void>.error(StateError('Editor is not mounted.')),
        onRenamePath: (from, to, [force = false]) => _editorKey.currentState?.renamePath(from, to, force) ??
            Future<void>.error(StateError('Editor is not mounted.')),
        onDuplicatePath: (from, to) => _editorKey.currentState?.duplicatePath(from, to) ??
            Future<void>.error(StateError('Editor is not mounted.')),
        onImportFiles: _importFiles,
        onImportProject: _importProject,
        onExportProject: () => _exportProject('zip'),
        onExportLove: () => _exportProject('love'),
        onExportJson: () => _exportProject('json'),
        onExportActiveFile: _exportActiveFile,
        onResetWorkspace: () => _editorKey.currentState?.resetWorkspace() ??
            Future<void>.error(StateError('Editor is not mounted.')),
      ),
      EditorScreen(
        key: _editorKey,
        activeFile: _activeFile,
        onActiveFileChanged: _onEditorFileChanged,
        onWorkspaceChanged: () {
          if (mounted) setState(() => _workspaceVersion++);
        },
      ),
      RunnerScreen(
        projectName: _projectName,
        loadProjectFiles: () => _editorKey.currentState?.exportProjectFiles() ??
            Future<Map<String, String>>.error(StateError('Editor is not mounted.')),
      ),
      const AiChatScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      appBar: PreferredSize(
              preferredSize: const Size.fromHeight(44),
              child: AppBar(
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: TokyoNightColors.border),
          ),
          titleSpacing: 14,
          title: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: TokyoNightColors.selection,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: TokyoNightColors.blue.withValues(alpha: 0.45)),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.bolt_rounded, size: 15, color: TokyoNightColors.blue),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _projectName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'main · $_activeFile · v0.1.7',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: TokyoNightColors.comment),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            const PresenceBadge(login: 'offline', isOnline: false),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: _runProject,
                style: FilledButton.styleFrom(
                  backgroundColor: TokyoNightColors.green,
                  foregroundColor: TokyoNightColors.bgDark,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  minimumSize: const Size(0, 32),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: const Text('Run'),
              ),
            ),
          ],
        ),
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: TokyoNightColors.bgDark,
          border: Border(top: BorderSide(color: TokyoNightColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.folder_outlined), label: 'Files'),
            NavigationDestination(icon: Icon(Icons.code_rounded), label: 'Code'),
            NavigationDestination(icon: Icon(Icons.play_circle_outline), label: 'Run'),
            NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: 'AI'),
            NavigationDestination(icon: Icon(Icons.sync_rounded), label: 'Sync'),
          ],
        ),
      ),
    );
  }
}
