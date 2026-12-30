import 'package:flutter/material.dart';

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
  int _index = 1; // Default to Code tab for fast IDE flow.
  String _activeFile = 'main.lua';
  final String _projectName = 'pluse-starter';
  bool _runnerFullscreen = false;

  void _openFile(String filePath) {
    setState(() {
      _activeFile = filePath;
      _index = 1;
      _runnerFullscreen = false;
    });
  }

  void _onEditorFileChanged(String filePath) {
    if (filePath == _activeFile) return;
    setState(() => _activeFile = filePath);
  }

  void _runProject() {
    setState(() => _index = 2);
  }

  void _setRunnerFullscreen(bool enabled) {
    setState(() => _runnerFullscreen = enabled);
  }

  @override
  Widget build(BuildContext context) {
    final hideChrome = _index == 2 && _runnerFullscreen;
    final pages = [
      ProjectsScreen(
        activeProject: _projectName,
        activeFile: _activeFile,
        onOpenFile: _openFile,
      ),
      EditorScreen(
        activeFile: _activeFile,
        onActiveFileChanged: _onEditorFileChanged,
      ),
      RunnerScreen(
        projectName: _projectName,
        isActive: _index == 2,
        onFullscreenChanged: _setRunnerFullscreen,
      ),
      const AiChatScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      appBar: hideChrome
          ? null
          : PreferredSize(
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
                      'main · $_activeFile · v0.1.3',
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
      bottomNavigationBar: hideChrome
          ? null
          : Container(
        decoration: const BoxDecoration(
          color: TokyoNightColors.bgDark,
          border: Border(top: BorderSide(color: TokyoNightColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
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
