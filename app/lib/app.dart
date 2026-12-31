import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/chat/ai_chat_screen.dart';
import 'features/editor/editor_screen.dart';
import 'features/presence/presence_badge.dart';
import 'features/projects/projects_screen.dart';
import 'features/runner/runner_screen.dart';
import 'features/settings/settings_screen.dart';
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
  String _activeFile = 'main.lua';
  final String _projectName = 'pluse-starter';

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

  @override
  Widget build(BuildContext context) {
    final pages = [
      ProjectsScreen(
        activeProject: _projectName,
        activeFile: _activeFile,
        onOpenFile: _openFile,
      ),
      EditorScreen(
        key: _editorKey,
        activeFile: _activeFile,
        onActiveFileChanged: _onEditorFileChanged,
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
                      'main · $_activeFile · v0.1.5',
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
