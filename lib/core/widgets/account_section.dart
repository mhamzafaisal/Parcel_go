import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import 'app_card.dart';

class AccountSection extends StatelessWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _AccountTile(
          icon: Icons.edit_outlined,
          title: 'Edit profile',
          onTap: () => context.push('/edit-profile'),
        ),
        const SizedBox(height: 10),
        _AccountTile(
          icon: Icons.lock_outline,
          title: 'Change password',
          onTap: () => context.push('/change-password'),
        ),
        const SizedBox(height: 10),
        _AccountTile(
          icon: Icons.delete_outline,
          title: 'Delete account',
          danger: true,
          onTap: () => context.push('/delete-account'),
        ),
      ],
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.green;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: danger ? AppColors.danger : null),
            ),
          ),
          Icon(Icons.chevron_right, color: context.muted),
        ],
      ),
    );
  }
}
