import 'package:flutter/services.dart';

class ImportedWorkspace {
  const ImportedWorkspace({
    required this.files,
    required this.folders,
    required this.isProject,
    required this.projectName,
  });

  final Map<String, String> files;
  final List<String> folders;
  final bool isProject;
  final String projectName;
}

/// Uses Android's Storage Access Framework so project files stay under the
/// location chosen by the user and no broad storage permission is needed.
class WorkspaceTransfer {
  static const _channel = MethodChannel('studio.pluse.love/runner');

  Future<ImportedWorkspace?> importWorkspace({bool projectOnly = false}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>('importWorkspace', {
      'projectOnly': projectOnly,
    });
    if (result == null || result['cancelled'] == true) return null;
    _throwIfFailed(result);
    final rawFiles = result['files'];
    if (rawFiles is! Map) throw StateError('Import không có danh sách file hợp lệ.');
    final files = <String, String>{};
    for (final entry in rawFiles.entries) {
      if (entry.key is String && entry.value is String) {
        files[entry.key as String] = entry.value as String;
      }
    }
    final rawFolders = result['folders'];
    return ImportedWorkspace(
      files: files,
      folders: rawFolders is List ? rawFolders.whereType<String>().toList() : const [],
      isProject: result['archive'] == true,
      projectName: result['project']?.toString() ?? 'imported-project',
    );
  }

  Future<String?> exportProject({
    required Map<String, String> files,
    required List<String> folders,
    required String projectName,
    String format = 'zip',
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>('exportWorkspace', {
      'files': files,
      'folders': folders,
      'projectName': projectName,
      'format': format,
    });
    if (result == null || result['cancelled'] == true) return null;
    _throwIfFailed(result);
    return result['name']?.toString();
  }

  Future<String?> exportFile({required String filename, required String content}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>('exportFile', {
      'filename': filename,
      'content': content,
    });
    if (result == null || result['cancelled'] == true) return null;
    _throwIfFailed(result);
    return result['name']?.toString();
  }

  void _throwIfFailed(Map<String, dynamic> result) {
    if (result['ok'] != true) {
      throw StateError(result['error']?.toString() ?? 'Workspace file transfer failed.');
    }
  }
}
