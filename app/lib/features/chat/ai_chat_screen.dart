import 'package:flutter/material.dart';
import '../../theme/tokyo_night.dart';

/// Phase 2 AI assistant screen shell (AI provider + daily quota bar).
class AiChatScreen extends StatelessWidget {
  const AiChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: TokyoNightColors.surface,
            border: Border(bottom: BorderSide(color: TokyoNightColors.border)),
          ),
          child: const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 16, color: TokyoNightColors.purple),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AI Provider · OpenRouter (BYOK ready, chờ API key)',
                  style: TextStyle(fontSize: 12, color: TokyoNightColors.fgMuted),
                ),
              ),
              Text(
                'Quota: --',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: TokyoNightColors.comment,
                ),
              ),
            ],
          ),
        ),
        const Expanded(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.smart_toy_outlined, size: 36, color: TokyoNightColors.purple),
                  SizedBox(height: 12),
                  Text(
                    'Single AI Assistant (Phase 2)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: TokyoNightColors.fg,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Will call the selected AI provider (OpenRouter/BYOK) using credentials stored in secure storage, and operate exclusively through the Pluse Tool Layer with verified evidence.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: TokyoNightColors.comment, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: const BoxDecoration(
            color: TokyoNightColors.surface,
            border: Border(top: BorderSide(color: TokyoNightColors.border)),
          ),
          child: Row(
            children: [
              const Expanded(
                child: TextField(
                  enabled: false,
                  decoration: InputDecoration(hintText: 'Configure OpenRouter / BYOK API key to enable AI...'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: null,
                style: IconButton.styleFrom(backgroundColor: TokyoNightColors.selection),
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
