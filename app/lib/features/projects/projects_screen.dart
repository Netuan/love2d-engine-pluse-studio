import 'package:flutter/material.dart';

import '../../theme/tokyo_night.dart';

typedef WorkspaceAction = Future<void> Function(String path);
typedef WorkspaceMoveAction = Future<void> Function(String from, String to);

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    super.key,
    required this.activeProject,
    required this.activeFile,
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
  });

  final String activeProject;
  final String activeFile;
  final ValueChanged<String> onOpenFile;
  final Future<Map<String, List<String>>> Function() loadWorkspaceIndex;
  final Future<void> Function(String path) onCreateFile;
  final Future<void> Function(String path) onCreateFolder;
  final WorkspaceAction onDeletePath;
  final WorkspaceMoveAction onRenamePath;
  final WorkspaceMoveAction onDuplicatePath;
  final Future<void> Function() onImportFiles;
  final Future<void> Function() onImportProject;
  final Future<void> Function() onExportProject;
  final Future<void> Function() onExportLove;
  final Future<void> Function() onExportJson;
  final Future<void> Function() onExportActiveFile;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  Map<String, List<String>> _workspace = const {'files': [], 'folders': []};
  String _query = '';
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

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final workspace = await widget.loadWorkspaceIndex();
      if (mounted) setState(() => _workspace = workspace);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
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

  Future<void> _create(String kind) async {
    final value = await _askPath(
      title: kind == 'folder' ? 'Tạo thư mục' : 'Tạo file',
      initial: kind == 'folder' ? 'src' : 'src/new_file.lua',
      hint: kind == 'folder' ? 'vd. assets/images' : 'vd. src/player.lua',
    );
    if (value == null || !mounted) return;
    await _perform(() => kind == 'folder' ? widget.onCreateFolder(value) : widget.onCreateFile(value));
  }

  Future<void> _rename(String path) async {
    final value = await _askPath(title: 'Đổi tên / di chuyển', initial: path, hint: 'Đường dẫn mới');
    if (value == null || value == path || !mounted) return;
    await _perform(() => widget.onRenamePath(path, value));
  }

  Future<void> _duplicate(String path) async {
    final dot = path.lastIndexOf('.');
    final suggestion = dot > path.lastIndexOf('/') ? '${path.substring(0, dot)}_copy${path.substring(dot)}' : '${path}_copy';
    final value = await _askPath(title: 'Nhân bản', initial: suggestion, hint: 'Đường dẫn bản sao');
    if (value == null || !mounted) return;
    await _perform(() => widget.onDuplicatePath(path, value));
  }

  Future<void> _delete(String path) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Xóa "$path"?'),
        content: const Text('Thao tác này xóa file hoặc toàn bộ nội dung thư mục khỏi workspace.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed == true && mounted) await _perform(() => widget.onDeletePath(path));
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
          onTap: folder ? null : () => widget.onOpenFile(path),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(children: [
              Icon(folder ? Icons.folder_rounded : Icons.description_outlined, color: iconColor, size: 19),
              const SizedBox(width: 9),
              Expanded(child: Text(path, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
              Text(extension, style: TextStyle(fontSize: 9, color: iconColor, fontWeight: FontWeight.w700)),
              PopupMenuButton<String>(
                enabled: !_busy,
                padding: EdgeInsets.zero,
                iconSize: 19,
                onSelected: (action) {
                  if (action == 'rename') _rename(path);
                  if (action == 'duplicate') _duplicate(path);
                  if (action == 'delete') _delete(path);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'rename', child: ListTile(dense: true, leading: Icon(Icons.drive_file_rename_outline), title: Text('Đổi tên / di chuyển'))),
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
    final files = (_workspace['files'] ?? const <String>[]).where((path) => path.toLowerCase().contains(query)).toList()..sort();
    final folders = (_workspace['folders'] ?? const <String>[]).where((path) => path.toLowerCase().contains(query)).toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(13), child: Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: TokyoNightColors.selection, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.layers_rounded, color: TokyoNightColors.blue, size: 20)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.activeProject, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 2),
            const Text('Project workspace · local', style: TextStyle(fontSize: 11, color: TokyoNightColors.comment)),
          ])),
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
              PopupMenuItem(value: 'import-files', child: ListTile(dense: true, leading: Icon(Icons.file_open_outlined), title: Text('Nhập file'))),
              PopupMenuItem(value: 'import-project', child: ListTile(dense: true, leading: Icon(Icons.folder_zip_outlined), title: Text('Nhập project'))),
              PopupMenuDivider(),
              PopupMenuItem(value: 'export-file', child: ListTile(dense: true, leading: Icon(Icons.download_outlined), title: Text('Xuất file đang mở'))),
              PopupMenuItem(value: 'export-love', child: ListTile(dense: true, leading: Icon(Icons.videogame_asset_outlined), title: Text('Xuất game .love'))),
              PopupMenuItem(value: 'export-zip', child: ListTile(dense: true, leading: Icon(Icons.archive_outlined), title: Text('Xuất project ZIP'))),
              PopupMenuItem(value: 'export-json', child: ListTile(dense: true, leading: Icon(Icons.data_object_rounded), title: Text('Sao lưu JSON'))),
            ],
          ),
        ]))),
        const SizedBox(height: 10),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          style: const TextStyle(fontSize: 13, color: TokyoNightColors.fg),
          decoration: const InputDecoration(hintText: 'Tìm file hoặc thư mục', prefixIcon: Icon(Icons.search_rounded, size: 18), isDense: true),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: TokyoNightColors.red, fontSize: 12))),
        Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('PROJECT FILES', style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: TokyoNightColors.comment)),
          Text('${files.length} files · ${folders.length} folders', style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: TokyoNightColors.comment)),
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
