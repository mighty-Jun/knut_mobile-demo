import 'package:flutter/material.dart';

import '../features/shell/app_shell.dart';

/// P0 골격 단계용 임시 화면.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    super.key,
    required this.title,
    this.note = '구현 예정',
    this.icon = Icons.construction_outlined,
  });

  final String title;
  final String note;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: KnutAppBar(title: title),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(note, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
