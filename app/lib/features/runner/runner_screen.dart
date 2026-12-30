import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/tokyo_night.dart';

/// Launches a project in the separately installed Pluse Runner companion app.
class RunnerScreen extends StatefulWidget {
  const RunnerScreen({
    super.key,
    required this.projectName,
    required this.loadProjectFiles,
  });

  final String projectName;
  final Future<Map<String, String>> Function() loadProjectFiles;

  @override
  State<RunnerScreen> createState() => _RunnerScreenState();
}

class _RunnerScreenState extends State<RunnerScreen> {
  static const _channel = MethodChannel('studio.pluse.love/runner');
  static const _maxLogs = 200;
  static const _visibleLogs = 40;
  bool _isLaunching = false;
  String _status = 'Game opens full-screen in Pluse Runner';
  final List<String> _logs = [];

  void _addLog(String line) {
    _logs.add(line);
    if (_logs.length > _maxLogs) _logs.removeAt(0);
  }

  Future<void> _launchRunner() async {
    if (_isLaunching) return;
    setState(() {
      _isLaunching = true;
      _status = 'Checking Pluse Runner…';
    });
    try {
      final runtime = await _channel.invokeMapMethod<String, dynamic>('getRuntimeStatus');
      if (!mounted) return;
      if (runtime?['installed'] != true) {
        setState(() {
          _status = 'Pluse Runner is not installed';
          _addLog('[blocked] Install the Pluse Runner companion APK, then try Run again.');
        });
        return;
      }

      setState(() => _status = 'Packaging project…');
      final files = await widget.loadProjectFiles();
      if (!mounted) return;
      final result = await _channel.invokeMapMethod<String, dynamic>('runProject', {
        'projectPath': widget.projectName,
        'files': files,
        'entry': 'main.lua',
      });
      if (!mounted) return;
      setState(() {
        _status = result?['ok'] == true ? 'Opening Pluse Runner' : 'Could not launch';
        _addLog('[runner] ${result ?? 'empty response'}');
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _status = 'Launcher unavailable in this Studio build';
        _addLog('[blocked] Rebuild Studio with the Pluse Runner launcher enabled.');
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = 'Launch failed';
        _addLog('[error] $error');
      });
    } finally {
      if (mounted) setState(() => _isLaunching = false);
    }
  }

  Widget _buildRunnerCard() {
    return Container(
      decoration: BoxDecoration(
        color: TokyoNightColors.bgDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TokyoNightColors.borderStrong, width: 1.2),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: TokyoNightColors.selection,
                  border: Border.all(color: TokyoNightColors.blue, width: 2),
                ),
                child: const Icon(
                  Icons.videogame_asset_outlined,
                  size: 32,
                  color: TokyoNightColors.blue,
                ),
              ),
              const SizedBox(height: 16),
              Text(widget.projectName, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: TokyoNightColors.comment),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isLaunching ? null : _launchRunner,
                style: FilledButton.styleFrom(
                  backgroundColor: TokyoNightColors.green,
                  foregroundColor: TokyoNightColors.bgDark,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Launch Pluse Runner'),
              ),
              const SizedBox(height: 14),
              const Text(
                'The game runs full-screen in the companion app. Press Back to return here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: TokyoNightColors.fgMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        AspectRatio(aspectRatio: 9 / 13, child: _buildRunnerCard()),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'LAUNCH LOGS',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                        color: TokyoNightColors.comment,
                      ),
                    ),
                    if (_logs.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(_logs.clear),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Clear',
                          style: TextStyle(fontSize: 11, color: TokyoNightColors.blue),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_logs.isEmpty)
                  const Text(
                    'No launch attempts yet. Game output and Lua errors are available in Android logcat.',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: TokyoNightColors.fgMuted,
                    ),
                  )
                else
                  SizedBox(
                    height: 160,
                    child: ListView.builder(
                      reverse: true,
                      itemCount: _logs.length > _visibleLogs ? _visibleLogs : _logs.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          _logs[_logs.length - 1 - index],
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: TokyoNightColors.fg,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
