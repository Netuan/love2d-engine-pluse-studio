import 'package:flutter/material.dart';
import '../../theme/tokyo_night.dart';

/// GitHub auth, presence polling, SHA conflict settings & build status.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cloud_outlined, size: 18, color: TokyoNightColors.cyan),
                    const SizedBox(width: 8),
                    Text('GitHub Backend', style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Fine-grained PAT (repo) or OAuth device flow. Tokens are stored only in flutter_secure_storage.',
                  style: TextStyle(fontSize: 12, color: TokyoNightColors.comment, height: 1.45),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: null,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: TokyoNightColors.borderStrong),
                      foregroundColor: TokyoNightColors.fg,
                    ),
                    icon: const Icon(Icons.key_rounded, size: 16),
                    label: const Text('Connect GitHub (Phase 1 wiring)'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Column(
            children: [
              ListTile(
                dense: true,
                leading: Icon(Icons.people_outline, color: TokyoNightColors.green, size: 20),
                title: Text('Presence polling'),
                subtitle: Text('branch `presence`, 12s interval w/ ETag'),
                trailing: Text('40s TTL', style: TextStyle(color: TokyoNightColors.comment, fontSize: 11)),
              ),
              Divider(height: 1, color: TokyoNightColors.border),
              ListTile(
                dense: true,
                leading: Icon(Icons.compare_arrows_rounded, color: TokyoNightColors.yellow, size: 20),
                title: Text('Conflict protection'),
                subtitle: Text('Always send file SHA on write'),
                trailing: Text('HTTP 409', style: TextStyle(color: TokyoNightColors.yellow, fontSize: 11)),
              ),
              Divider(height: 1, color: TokyoNightColors.border),
              ListTile(
                dense: true,
                leading: Icon(Icons.auto_awesome_outlined, color: TokyoNightColors.purple, size: 20),
                title: Text('AI provider'),
                subtitle: Text('OpenRouter default · BYOK OpenAI-compatible'),
                trailing: Text('Phase 2', style: TextStyle(color: TokyoNightColors.yellow, fontSize: 11)),
              ),
              Divider(height: 1, color: TokyoNightColors.border),
              ListTile(
                dense: true,
                leading: Icon(Icons.palette_outlined, color: TokyoNightColors.purple, size: 20),
                title: Text('Theme'),
                subtitle: Text('Tokyo Night Deep (Portrait locked)'),
                trailing: Text('#11131C', style: TextStyle(fontFamily: 'monospace', color: TokyoNightColors.blue, fontSize: 11)),
              ),
              Divider(height: 1, color: TokyoNightColors.border),
              ListTile(
                dense: true,
                leading: Icon(Icons.info_outline_rounded, color: TokyoNightColors.blue, size: 20),
                title: Text('Pluse Studio'),
                subtitle: Text('CodeMirror 6 · Multi-project · Runner OpenGL ES'),
                trailing: Text('v0.1.8', style: TextStyle(fontFamily: 'monospace', color: TokyoNightColors.blue, fontSize: 11)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
