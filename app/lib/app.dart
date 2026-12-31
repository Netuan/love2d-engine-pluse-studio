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
  String _activeProjectId = 'pluse-starter';
  List<Map<String, dynamic>> _projects = const [];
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

  Future<void> _loadProjects() async {
    try {
      final data = await _editorKey.currentState?.listProjects();
      if (data == null || !mounted) return;
      final list = data['projects'];
      final activeName = data['activeName'];
      final activeId = data['activeId'];
      if (!mounted) return;
      setState(() {
        if (list is List) {
          _projects = list.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
        }
        if (activeName is String && activeName.isNotEmpty) _projectName = activeName;
        if (activeId is String && activeId.isNotEmpty) _activeProjectId = activeId;
      });
    } catch (_) {
      // Keep last known project list if WebView is not ready yet.
    }
  }

  Future<String?> _askProjectName({required String title, String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Tên project', hintText: 'vd. my-game'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Xác nhận')),
        ],
      ),
    );
    controller.dispose();
    return result?.isEmpty == true ? null : result;
  }

  Future<void> _createProject() async {
    final name = await _askProjectName(title: 'Tạo project mới', initial: 'my-game');
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await _editorKey.currentState?.createProject(name);
      await _loadProjects();
      if (mounted) setState(() => _workspaceVersion++);
      _workspaceMessage('Đã tạo project "$name".');
    } catch (error) {
      _workspaceMessage('Tạo project thất bại: $error');
    }
  }

  Future<void> _switchToProject(String id) async {
    try {
      await _editorKey.currentState?.switchProject(id);
      await _loadProjects();
      if (mounted) setState(() {
        _workspaceVersion++;
        _activeFile = 'main.lua';
      });
    } catch (error) {
      _workspaceMessage('Chuyển project thất bại: $error');
    }
  }

  Future<void> _renameProject(String id, String current) async {
    final name = await _askProjectName(title: 'Đổi tên project', initial: current);
    if (name == null || name.isEmpty || name == current || !mounted) return;
    try {
      await _editorKey.currentState?.renameProject(id, name);
      await _loadProjects();
    } catch (error) {
      _workspaceMessage('Đổi tên thất bại: $error');
    }
  }

  Future<void> _deleteProject(String id, String name) async {
    if (id == _activeProjectId) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Xóa project "$name"?'),
        content: const Text('Toàn bộ file/folder của project này sẽ bị xóa khỏi localStorage.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _editorKey.currentState?.deleteProject(id);
      await _loadProjects();
      if (mounted) setState(() => _workspaceVersion++);
      _workspaceMessage('Đã xóa project "$name".');
    } catch (error) {
      _workspaceMessage('Xóa project thất bại: $error');
    }
  }

  void _openProjectsSheet() {
    _dismissKeyboard();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: TokyoNightColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Text('Projects', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const Spacer(),
              TextButton.icon(
                onPressed: () { Navigator.pop(sheetContext); _createProject(); },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tạo project'),
              ),
            ]),
            const SizedBox(height: 6),
            if (_projects.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Chưa có project.', style: TextStyle(fontSize: 12, color: TokyoNightColors.comment))),
            ..._projects.map((project) {
              final id = (project['id'] ?? '').toString();
              final name = (project['name'] ?? id).toString();
              final active = id == _activeProjectId;
              return ListTile(
                dense: true,
                leading: Icon(active ? Icons.folder_special : Icons.folder_outlined, color: active ? TokyoNightColors.blue : TokyoNightColors.comment, size: 20),
                title: Text(name, style: const TextStyle(fontSize: 13)),
                subtitle: Text(active ? 'Đang mở' : 'Chạm để chuyển', style: const TextStyle(fontSize: 10, color: TokyoNightColors.comment)),
                onTap: () { Navigator.pop(sheetContext); _switchToProject(id); },
                trailing: PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'rename') _renameProject(id, name);
                    if (action == 'delete') _deleteProject(id, name);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
                    if (!active) const PopupMenuItem(value: 'delete', child: Text('Xóa project')),
                  ],
                ),
              );
            }),
          ]),
        ),
      ),
    );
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
        onOpenProjects: _openProjectsSheet,
      ),
      EditorScreen(
        key: _editorKey,
        activeFile: _activeFile,
        onActiveFileChanged: _onEditorFileChanged,
        onWorkspaceChanged: () {
          if (mounted) setState(() => _workspaceVersion++);
        },
        onProjectsChanged: _loadProjects,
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
                    InkWell(
                      onTap: _openProjectsSheet,
                      borderRadius: BorderRadius.circular(4),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(
                            _projectName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const Icon(Icons.unfold_more, size: 13, color: TokyoNightColors.blue),
                      ]),
                    ),
                    Text(
                      'main · $_activeFile · v0.1.8',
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
