import 'package:flutter/material.dart';
import 'package:chores/app/theme.dart';

const sectionTitleStyle = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary);
const sectionHintStyle = TextStyle(fontSize: 13, color: AppColors.textSecondary);

/// A Profile card like the Household one: a title, then [children].
class SectionCard extends StatelessWidget {
  final String title;
  final Widget? action;
  final List<Widget> children;

  const SectionCard(
      {super.key, required this.title, this.action, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: sectionTitleStyle)),
              ?action,
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Fires a write without waiting for the server ack (offline-friendly); a
/// failure shows [message] for that error in a SnackBar.
void writeOrSnack(BuildContext context, Future<void> write,
    {String Function(Object error)? message}) {
  final messenger = ScaffoldMessenger.of(context);
  write.then<void>((_) {}, onError: (Object e) {
    messenger.showSnackBar(
        SnackBar(content: Text(message?.call(e) ?? 'Could not save: $e')));
  });
}

/// Small 44px-tall action button used across the points sections.
ButtonStyle compactButtonStyle(Color color) => OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color, width: 1.5),
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

/// Asks before deleting; true when confirmed.
Future<bool> confirmDelete(BuildContext context,
    {required String title, required String message}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title, style: const TextStyle(color: AppColors.textPrimary)),
      content:
          Text(message, style: const TextStyle(color: AppColors.textSecondary)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Delete', style: TextStyle(color: AppColors.error)),
        ),
      ],
    ),
  );
  return ok == true;
}
