import 'package:flutter/material.dart';

import '../../../core/theme/typography.dart';
import '../../../core/utils/time_ago.dart';
import '../../../data/models/models.dart';
import '../../widgets/common/user_avatar.dart';

/// Something a member wrote about a goal.
class MemberMessage extends StatelessWidget {
  final User? user;
  final String text;
  final DateTime date;
  final VoidCallback? onDelete;

  const MemberMessage({
    super.key,
    required this.user,
    required this.text,
    required this.date,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            initials: user?.initials ?? '?',
            imageUrl: user?.avatarUrl,
            radius: 16,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: user?.displayLabel ?? 'Former member',
                    style: AppTypography.bodyMedium.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                    children: [
                      TextSpan(
                        text: '  ${timeAgo(date)}',
                        style: AppTypography.bodySmall.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(text),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 20),
              tooltip: 'Delete',
            ),
        ],
      ),
    );
  }
}
