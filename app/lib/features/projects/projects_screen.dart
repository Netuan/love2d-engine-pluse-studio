import 'package:flutter/material.dart';

import '../../theme/tokyo_night.dart';

typedef WorkspaceAction = Future<void> Function(String path, [bool force]);
typedef WorkspaceMoveAction = Future<void> Function(String from, String to, [bool force]);
typedef WorkspaceCopyAction = Future<void> Function(String from, String to);

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    super.key,
    required this.activeProject,
    required this.activeFile,
    required this.workspaceVersion,
    required this.onOpenFile,
    required this.loadWorkspaceIndex,
    required this.onCreateFile,
    required this.onCreateFolder,
    required this.onDeletePath,
    required this.onRenamePath,
    required this.onDuplicatePath,
    required this.onImportFiles,
    required this.onImportProject,
    required this.onExportProject,
    required this.onExportLove,
    required this.onExportJson,
    required this.onExportActiveFile,
    required this.onResetWorkspace,
    required this.onOpenProjects,
  });

  final String activeProject;
  final String activeFile;
  final int workspaceVersion;
  final ValueChanged<String> onOpenFile;
  final Future<Map<String, List<String>>> Function() loadWorkspaceIndex;
  final Future<void> Function(String path) onCreateFile;
  final Future<void> Function(String path) onCreateFolder;
  final WorkspaceAction onDeletePath;
  final WorkspaceMoveAction onRenamePath;
  final WorkspaceCopyAction onDuplicatePath;
  final Future<void> Function() onImportFiles;
  final Future<void> Function() onImportProject;
  final Future<void> Function() onExportProject;
  final Future<void> Function() onExportLove;
  final Future<void> Function() onExportJson;
  final Future<void> Function() onExportActiveFile;
  final Future<void> Function() onResetWorkspace;
  final VoidCallback onOpenProjects;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  Map<String, List<String>> _workspace = const {'files': [], 'folders': []};
  String _query = '';
  String _folder = '';
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // IndexedStack builds the Files page before the editor sibling has mounted.
    // Wait one frame so the editor key can resolve before asking it for files.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void didUpdateWidget(covariant ProjectsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workspaceVersion != oldWidget.workspaceVersion && !_busy) {
      _refresh();
    }
  }

  String _parent(String path) {
    final index = path.lastIndexOf('/');
    return index < 0 ? '' : path.substring(0, index);
  }

  bool _folderExists(String path) {
    final files = _workspace['files'] ?? const <String>[];
    final folders = _workspace['folders'] ?? const <String>[];
    return folders.contains(path) || files.any((entry) => entry.startsWith('$path/'));
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final workspace = await widget.loadWorkspaceIndex();
      if (mounted) {
        setState(() {
          _workspace = workspace;
          if (_folder.isNotEmpty && !_folderExists(_folder)) _folder = '';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    if (mounted) setState(() { _busy = true; _error = null; });
    try {
      await action();
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askPath({required String title, required String initial, required String hint}) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: hint, labelText: 'Đường dẫn trong project'),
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

  Future<bool> _confirmEntryChange(String title, String description) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Tiếp tục')),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _create(String kind) async {
    final prefix = _folder.isEmpty ? '' : '$_folder/';
    final value = await _askPath(
      title: kind == 'folder' ? 'Tạo thư mục' : 'Tạo file',
      initial: kind == 'folder' ? '${prefix}new_folder' : '${prefix}new_file.lua',
      hint: kind == 'folder' ? 'vd. assets/images' : 'vd. src/player.lua',
    );
    if (value == null || !mounted) return;
    await _perform(() => kind == 'folder' ? widget.onCreateFolder(value) : widget.onCreateFile(value));
  }

  Future<void> _rename(String path) async {
    final value = await _askPath(title: 'Đổi tên / di chuyển', initial: path, hint: 'Đường dẫn mới');
    if (value == null || value == path || !mounted) return;
    final isEntry = path == 'main.lua';
    if (isEntry && !(await _confirmEntryChange(
      'Đổi tên file chạy main.lua?',
      'LÖVE cần main.lua ở gốc project. Nếu xóa/đổi tên, bấm Run sẽ báo thiếu entry cho tới khi khôi phục template hoặc tạo lại main.lua.',
    ))) return;
    if (!mounted) return;
    await _perform(() => widget.onRenamePath(path, value, isEntry));
  }

  Future<void> _move(String path) async {
    final folders = (_workspace['folders'] ?? const <String>[])
        .where((entry) => entry != path && !entry.startsWith('$path/'))
        .toList()
      ..sort();
    final destination = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Di chuyển "$path" tới'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(dialogContext, ''), child: const Text('Gốc project')),
          ...folders.map((folder) => SimpleDialogOption(
            key: ValueKey(folder),
            onPressed: () => Navigator.pop(dialogContext, folder),
            child: Text(folder),
          )),
        ],
      ),
    );
    if (destination == null || !mounted) return;
    final name = path.split('/').last;
    final target = destination.isEmpty ? name : '$destination/$name';
    if (target == path) return;
    final isEntry = path == 'main.lua';
    if (isEntry && !(await _confirmEntryChange(
      'Di chuyển file chạy main.lua?',
      'LÖVE cần main.lua ở gốc project. Nếu chuyển đi nơi khác, bấm Run sẽ báo thiếu entry.',
    ))) return;
    if (!mounted) return;
    await _perform(() => widget.onRenamePath(path, target, isEntry));
  }

  Future<void> _duplicate(String path) async {
    final dot = path.lastIndexOf('.');
    final suggestion = dot > path.lastIndexOf('/') ? '${path.substring(0, dot)}_copy${path.substring(dot)}' : '${path}_copy';
    final value = await _askPath(title: 'Nhân bản', initial: suggestion, hint: 'Đường dẫn bản sao');
    if (value == null || !mounted) return;
    await _perform(() => widget.onDuplicatePath(path, value));
  }

  Future<void> _delete(String path) async {
    final isEntry = path == 'main.lua';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isEntry ? 'Xóa file chạy main.lua?' : 'Xóa "$path"?'),
        content: Text(isEntry
            ? 'Đây là file entry của LÖVE. Sau khi xóa, bấm Run sẽ báo thiếu main.lua cho tới khi khôi phục template.'
            : 'Thao tác này xóa file hoặc toàn bộ nội dung thư mục khỏi workspace.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed == true && mounted) await _perform(() => widget.onDeletePath(path, isEntry));
  }

  Future<void> _resetStarter() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Khôi phục template mặc định?'),
        content: const Text('Toàn bộ file/folder hiện tại sẽ được thay bằng starter LÖVE mặc định.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Khôi phục')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _perform(() async {
      await widget.onResetWorkspace();
      if (mounted) setState(() => _folder = '');
    });
  }

  Future<void> _workspaceTransfer(String action) async {
    final callback = switch (action) {
      'import-files' => widget.onImportFiles,
      'import-project' => widget.onImportProject,
      'export-zip' => widget.onExportProject,
      'export-love' => widget.onExportLove,
      'export-json' => widget.onExportJson,
      'export-file' => widget.onExportActiveFile,
      _ => null,
    };
    if (action == 'projects') {
      widget.onOpenProjects();
      return;
    }
    if (action == 'reset-starter') {
      await _resetStarter();
      return;
    }
    if (callback != null) await _perform(callback);
  }

  Widget _entry(String path, {required bool folder}) {
    final selected = !folder && path == widget.activeFile;
    final extension = folder ? 'DIR' : path.contains('.') ? path.split('.').last.toUpperCase() : 'FILE';
    final iconColor = folder ? TokyoNightColors.yellow : extension == 'LUA' ? TokyoNightColors.blue : TokyoNightColors.teal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? TokyoNightColors.selection.withValues(alpha: 0.75) : TokyoNightColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: folder ? () => setState(() => _folder = path) : () => widget.onOpenFile(path),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(children: [
              Icon(folder ? Icons.folder_rounded : Icons.description_outlined, color: iconColor, size: 19),
              const SizedBox(width: 9),
              Expanded(child: Text(
                folder || _folder.isNotEmpty ? path.substring(path.lastIndexOf('/') + 1) : path,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              )),
              Text(extension, style: TextStyle(fontSize: 9, color: iconColor, fontWeight: FontWeight.w700)),
              PopupMenuButton<String>(
                enabled: !_busy,
                padding: EdgeInsets.zero,
                iconSize: 19,
                onSelected: (action) {
                  if (action == 'rename') _rename(path);
                  if (action == 'move') _move(path);
                  if (action == 'duplicate') _duplicate(path);
                  if (action == 'delete') _delete(path);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'move', child: ListTile(dense: true, leading: Icon(Icons.drive_file_move_outline), title: Text('Di chuyển tới thư mục'))),
                  const PopupMenuItem(value: 'rename', child: ListTile(dense: true, leading: Icon(Icons.drive_file_rename_outline), title: Text('Đổi tên / sửa đường dẫn'))),
                  const PopupMenuItem(value: 'duplicate', child: ListTile(dense: true, leading: Icon(Icons.copy_rounded), title: Text('Nhân bản'))),
                  const PopupMenuItem(value: 'delete', child: ListTile(dense: true, leading: Icon(Icons.delete_outline), title: Text('Xóa'))),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final allFiles = (_workspace['files'] ?? const <String>[]).where((path) => path.toLowerCase().contains(query)).toList()..sort();
    final allFolders = (_workspace['folders'] ?? const <String>[]).where((path) => path.toLowerCase().contains(query)).toList()..sort();
    final files = query.isEmpty
        ? allFiles.where((path) => _parent(path) == _folder).toList()
        : allFiles;
    final folders = query.isEmpty
        ? allFolders.where((path) => _parent(path) == _folder).toList()
        : allFolders;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(13), child: Row(children: [
          InkWell(
            onTap: widget.onOpenProjects,
            borderRadius: BorderRadius.circular(10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: TokyoNightColors.selection, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.layers_rounded, color: TokyoNightColors.blue, size: 20)),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(widget.activeProject, style: Theme.of(context).textTheme.titleMedium),
                  const Icon(Icons.unfold_more, size: 14, color: TokyoNightColors.blue),
                ]),
                const SizedBox(height: 2),
                const Text('Project workspace · local', style: TextStyle(fontSize: 11, color: TokyoNightColors.comment)),
              ]),
            ]),
          ),
          const Spacer(),
          PopupMenuButton<String>(
            enabled: !_busy,
            icon: const Icon(Icons.add_rounded, color: TokyoNightColors.blue),
            onSelected: _create,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'file', child: ListTile(dense: true, leading: Icon(Icons.note_add_outlined), title: Text('Tạo file'))),
              PopupMenuItem(value: 'folder', child: ListTile(dense: true, leading: Icon(Icons.create_new_folder_outlined), title: Text('Tạo thư mục'))),
            ],
          ),
          IconButton(onPressed: _busy ? null : _refresh, tooltip: 'Làm mới', icon: const Icon(Icons.refresh_rounded, size: 20)),
          PopupMenuButton<String>(
            enabled: !_busy,
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: _workspaceTransfer,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'projects', child: ListTile(dense: true, leading: Icon(Icons.folder_copy), title: Text('Quản lý project'))),
              PopupMenuItem(value: 'import-files', child: ListTile(dense: true, leading: Icon(Icons.file_open_outlined), title: Text('Nhập file'))),
              PopupMenuItem(value: 'import-project', child: ListTile(dense: true, leading: Icon(Icons.folder_zip_outlined), title: Text('Nhập project'))),
              PopupMenuDivider(),
              PopupMenuItem(value: 'export-file', child: ListTile(dense: true, leading: Icon(Icons.download_outlined), title: Text('Xuất file đang mở'))),
              PopupMenuItem(value: 'export-love', child: ListTile(dense: true, leading: Icon(Icons.videogame_asset_outlined), title: Text('Xuất game .love'))),
              PopupMenuItem(value: 'export-zip', child: ListTile(dense: true, leading: Icon(Icons.archive_outlined), title: Text('Xuất project ZIP'))),
              PopupMenuItem(value: 'export-json', child: ListTile(dense: true, leading: Icon(Icons.data_object_rounded), title: Text('Sao lưu JSON'))),
              PopupMenuDivider(),
              PopupMenuItem(value: 'reset-starter', child: ListTile(dense: true, leading: Icon(Icons.restore), title: Text('Khôi phục template mặc định'))),
            ],
          ),
        ]))),
        const SizedBox(height: 10),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          style: const TextStyle(fontSize: 13, color: TokyoNightColors.fg),
          decoration: const InputDecoration(hintText: 'Tìm file hoặc thư mục', prefixIcon: Icon(Icons.search_rounded, size: 18), isDense: true),
        ),
        if (_folder.isNotEmpty) Padding(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
          child: Row(children: [
            IconButton(
              onPressed: () => setState(() {
                final parent = _parent(_folder);
                _folder = parent;
              }),
              tooltip: 'Lùi lên thư mục cha',
              icon: const Icon(Icons.arrow_upward, size: 18, color: TokyoNightColors.blue),
              visualDensity: VisualDensity.compact,
            ),
            Expanded(child: Text('📁 $_folder', overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: TokyoNightColors.yellow))),
            TextButton(onPressed: () => setState(() => _folder = ''), child: const Text('Gốc', style: TextStyle(fontSize: 11))),
          ]),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: TokyoNightColors.red, fontSize: 12))),
        Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(_folder.isEmpty ? 'PROJECT FILES' : 'IN: $_folder', style: const TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: TokyoNightColors.comment)),
          Text('${allFiles.length} files · ${allFolders.length} folders', style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: TokyoNightColors.comment)),
        ])),
        if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (files.isEmpty && folders.isEmpty) const Padding(padding: EdgeInsets.all(18), child: Text('Workspace chưa sẵn sàng hoặc đang trống.', textAlign: TextAlign.center, style: TextStyle(color: TokyoNightColors.comment)))
        else ...[
          ...folders.map((path) => _entry(path, folder: true)),
          ...files.map((path) => _entry(path, folder: false)),
        ],
      ],
    );
  }
}
