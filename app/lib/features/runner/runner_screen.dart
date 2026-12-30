import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/tokyo_night.dart';

/// Portrait runner shell supporting two modes:
/// 1. Windowed (non-full): game preview + console logs.
/// 2. Fullscreen: edge-to-edge canvas with minimal floating HUD pill.
class RunnerScreen extends StatefulWidget {
  const RunnerScreen({
    super.key,
    required this.projectName,
    this.isActive = true,
    this.onFullscreenChanged,
  });

  final String projectName;
  final bool isActive;
  final ValueChanged<bool>? onFullscreenChanged;

  @override
  State<RunnerScreen> createState() => _RunnerScreenState();
}

class _RunnerScreenState extends State<RunnerScreen> {
  static const _channel = MethodChannel('studio.pluse.love/runner');
  static const _maxLogs = 200;
  bool _isFullscreen = false;
  String _status = 'Idle — LÖVE native bridge waiting for Phase 0 native build';
  final List<String> _logs = [];

  @override
  void didUpdateWidget(covariant RunnerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive && _isFullscreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.isActive && _isFullscreen) {
          _setFullscreen(false);
        }
      });
    }
  }

  void _addLog(String line) {
    _logs.add(line);
    if (_logs.length > _maxLogs) {
      _logs.removeAt(0);
    }
  }

  Future<void> _setFullscreen(bool enabled) async {
    setState(() => _isFullscreen = enabled);
    widget.onFullscreenChanged?.call(enabled);
    await SystemChrome.setEnabledSystemUIMode(
      enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  @override
  void dispose() {
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  Future<void> _launchNative() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('runProject', {
        'projectPath': widget.projectName,
        'entry': 'main.lua',
        'orientation': 'portrait',
        'fullscreen': _isFullscreen,
      });
      setState(() {
        _status = res?['ok'] == true ? 'Running' : 'Error';
        _addLog('[runner] ${res ?? 'empty response'}');
      });
    } on MissingPluginException {
      setState(() {
        _status = 'Native LÖVE plugin not attached yet';
        _addLog('[blocked] MethodChannel studio.pluse.love/runner missing (expected until native CI spike)');
      });
    } catch (e) {
      setState(() {
        _status = 'Launch failed';
        _addLog('[error] $e');
      });
    }
  }

  Widget _buildViewport() {
    return Container(
      decoration: BoxDecoration(
        color: TokyoNightColors.bgDark,
        borderRadius: BorderRadius.circular(_isFullscreen ? 0 : 16),
        border: _isFullscreen
            ? null
            : Border.all(color: TokyoNightColors.borderStrong, width: 1.2),
      ),
      child: Stack(
        children: [
          Center(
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    _status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: TokyoNightColors.comment),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _launchNative,
                  style: FilledButton.styleFrom(
                    backgroundColor: TokyoNightColors.green,
                    foregroundColor: TokyoNightColors.bgDark,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Launch LÖVE Native'),
                ),
              ],
            ),
          ),
          if (_isFullscreen)
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: TokyoNightColors.bgDark.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: TokyoNightColors.borderStrong),
                      ),
                      child: Text(
                        '${widget.projectName} · FULL',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: TokyoNightColors.fg,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _setFullscreen(false),
                      style: FilledButton.styleFrom(
                        backgroundColor: TokyoNightColors.surface.withValues(alpha: 0.9),
                        foregroundColor: TokyoNightColors.fg,
                        side: const BorderSide(color: TokyoNightColors.borderStrong),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: const Size(0, 34),
                      ),
                      icon: const Icon(Icons.fullscreen_exit_rounded, size: 18),
                      label: const Text('Thu gọn', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildModeSwitch() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: TokyoNightColors.bgDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TokyoNightColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeButton(
              icon: Icons.splitscreen_outlined,
              label: 'Không full',
              selected: !_isFullscreen,
              onTap: () => _setFullscreen(false),
            ),
          ),
          Expanded(
            child: _ModeButton(
              icon: Icons.fullscreen_rounded,
              label: 'Full màn hình',
              selected: _isFullscreen,
              onTap: () => _setFullscreen(true),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isFullscreen) {
      return SizedBox.expand(child: _buildViewport());
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildModeSwitch(),
        const SizedBox(height: 12),
        AspectRatio(aspectRatio: 9 / 13, child: _buildViewport()),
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
                      'CONSOLE LOGS',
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
                    'No logs yet. Tap "Launch LÖVE Native" to probe the native bridge.',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: TokyoNightColors.fgMuted,
                    ),
                  )
                else
                  ..._logs.map(
                    (line) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        line,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: TokyoNightColors.fg,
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

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? TokyoNightColors.selection : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? TokyoNightColors.blue.withValues(alpha: 0.65) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? TokyoNightColors.blue : TokyoNightColors.comment),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? TokyoNightColors.fg : TokyoNightColors.comment,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
