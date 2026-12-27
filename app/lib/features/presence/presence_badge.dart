import 'package:flutter/material.dart';
import '../../theme/tokyo_night.dart';

class PresenceBadge extends StatelessWidget {
  const PresenceBadge({
    super.key,
    required this.login,
    required this.isOnline,
    this.editingFile,
  });

  final String login;
  final bool isOnline;
  final String? editingFile;

  @override
  Widget build(BuildContext context) {
    final dotColor = isOnline ? TokyoNightColors.green : TokyoNightColors.comment;
    final label = isOnline
        ? (editingFile != null ? '$login · $editingFile' : '$login online')
        : 'offline';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: TokyoNightColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isOnline
              ? TokyoNightColors.green.withValues(alpha: 0.4)
              : TokyoNightColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isOnline ? TokyoNightColors.fgMuted : TokyoNightColors.comment,
            ),
          ),
        ],
      ),
    );
  }
}
