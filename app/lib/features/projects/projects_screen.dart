import 'package:flutter/material.dart';
import '../../theme/tokyo_night.dart';

class _FileEntry {
  const _FileEntry(this.path, this.kind, {this.isLockedTest = false})
      : lockedBy = null;
  final String path;
  final String kind;
  final bool isLockedTest;
  final String? lockedBy;
}

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    super.key,
    required this.activeProject,
    required this.activeFile,
    required this.onOpenFile,
  });

  final String activeProject;
  final String activeFile;
  final ValueChanged<String> onOpenFile;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  static const _files = [
    _FileEntry('main.lua', 'lua'),
    _FileEntry('conf.lua', 'lua'),
    _FileEntry('src/pluse_math.lua', 'lua'),
    _FileEntry('tests/test_pluse_math.lua', 'test', isLockedTest: true),
    _FileEntry('.pluse/project.json', 'config'),
  ];

  String _query = '';

  @override
  Widget build(BuildContext context) {
    final trimmed = _query.trim().toLowerCase();
    final filtered = trimmed.isEmpty
        ? _files
        : _files.where((f) => f.path.toLowerCase().contains(trimmed)).toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: TokyoNightColors.selection,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.layers_rounded, color: TokyoNightColors.blue, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.activeProject, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 2),
                      const Text(
                        'GitHub Phase 0 probe OK · local starter template',
                        style: TextStyle(fontSize: 12, color: TokyoNightColors.comment),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          style: const TextStyle(fontSize: 13, color: TokyoNightColors.fg),
          decoration: const InputDecoration(
            hintText: 'Filter project files...',
            prefixIcon: Icon(Icons.search_rounded, size: 18, color: TokyoNightColors.comment),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PROJECT FILES',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w600,
                  color: TokyoNightColors.comment,
                ),
              ),
              Text(
                '${filtered.length}/${_files.length}',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: TokyoNightColors.comment,
                ),
              ),
            ],
          ),
        ),
        ...filtered.map((file) {
          final isSelected = file.path == widget.activeFile;
          final iconColor = switch (file.kind) {
            'lua' => TokyoNightColors.blue,
            'test' => TokyoNightColors.green,
            _ => TokyoNightColors.purple,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onOpenFile(file.path),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? TokyoNightColors.selection.withValues(alpha: 0.7)
                      : TokyoNightColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? TokyoNightColors.blue : TokyoNightColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      file.kind == 'test'
                          ? Icons.verified_outlined
                          : file.kind == 'config'
                              ? Icons.data_object_rounded
                              : Icons.description_outlined,
                      size: 18,
                      color: iconColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        file.path,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          color: TokyoNightColors.fg,
                        ),
                      ),
                    ),
                    if (file.lockedBy != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: TokyoNightColors.yellow.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'lock:${file.lockedBy}',
                          style: const TextStyle(fontSize: 10, color: TokyoNightColors.yellow),
                        ),
                      )
                    else if (file.isLockedTest)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: TokyoNightColors.green.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'locked',
                          style: TextStyle(fontSize: 10, color: TokyoNightColors.green),
                        ),
                      )
                    else
                      const Icon(Icons.chevron_right_rounded,
                          size: 18, color: TokyoNightColors.comment),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
