import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/month.dart';
import 'package:chores/features/budget/views/expense_form_sheet.dart';

/// Fires a write without waiting for the server ack (offline-friendly);
/// a failure shows a snackbar.
void writeInBackground(BuildContext context, Future<void> write) {
  final messenger = ScaffoldMessenger.of(context);
  write.then<void>((_) {}, onError: (Object e) {
    messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
  });
}

/// Mark paid / unpaid, edit or delete one expense.
void showExpenseActions(
    BuildContext context, WidgetRef ref, Expense expense, String currency) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(expense.title,
                style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600)),
            subtitle: Text(formatMoney(expense.amountCents, currency),
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
          if (!expense.isPaid)
            ListTile(
              leading: const Icon(Icons.check_circle_outline,
                  color: AppColors.accent),
              title: const Text('Mark paid'),
              onTap: () {
                Navigator.pop(sheet);
                showMarkPaid(context, ref, expense);
              },
            )
          else
            ListTile(
              leading: const Icon(Icons.undo, color: AppColors.textSecondary),
              title: const Text('Mark unpaid'),
              onTap: () {
                Navigator.pop(sheet);
                final hid = ref.read(householdIdProvider);
                if (hid == null) return;
                writeInBackground(
                    context, ref.read(budgetRepoProvider).markUnpaid(hid, expense));
              },
            ),
          ListTile(
            leading: const Icon(Icons.edit_outlined,
                color: AppColors.textSecondary),
            title: const Text('Edit'),
            onTap: () {
              Navigator.pop(sheet);
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => ExpenseFormSheet(expense: expense),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: AppColors.error),
            title: const Text('Delete', style: TextStyle(color: AppColors.error)),
            onTap: () {
              Navigator.pop(sheet);
              _confirmDelete(context, ref, expense);
            },
          ),
        ],
      ),
    ),
  );
}

/// Asks for the actual amount (prefilled with the estimate); paid today.
Future<void> showMarkPaid(
    BuildContext context, WidgetRef ref, Expense expense) async {
  final cents = await showDialog<int>(
    context: context,
    builder: (_) => _MarkPaidDialog(expense: expense),
  );
  final hid = ref.read(householdIdProvider);
  if (cents == null || hid == null || !context.mounted) return;
  writeInBackground(
    context,
    ref.read(budgetRepoProvider).markPaid(hid, expense,
        amountCents: cents, paidDate: ref.read(clockProvider)()),
  );
}

/// Pops the entered amount in cents.
class _MarkPaidDialog extends StatefulWidget {
  final Expense expense;
  const _MarkPaidDialog({required this.expense});

  @override
  State<_MarkPaidDialog> createState() => _MarkPaidDialogState();
}

class _MarkPaidDialogState extends State<_MarkPaidDialog> {
  late final _amount = TextEditingController(
      text: (widget.expense.amountCents / 100).toStringAsFixed(2));
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final cents = parseCents(_amount.text);
    if (cents == null) {
      setState(() => _error = 'Enter an amount, e.g. 6500,00');
      return;
    }
    Navigator.pop(context, cents);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text('Pay ${widget.expense.title}',
          style: const TextStyle(color: AppColors.textPrimary)),
      content: TextField(
        controller: _amount,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration:
            InputDecoration(labelText: 'Amount paid', errorText: _error),
        style: const TextStyle(color: AppColors.textPrimary),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        FilledButton(onPressed: _submit, child: const Text('Mark paid')),
      ],
    );
  }
}

Future<void> _confirmDelete(
    BuildContext context, WidgetRef ref, Expense expense) async {
  final recurring = expense.templateId != null;
  // 'one' = only this month, 'future' = this and future months.
  final choice = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Delete expense?',
          style: TextStyle(color: AppColors.textPrimary)),
      content: Text(
        recurring
            ? '"${expense.title}" repeats every month.'
            : 'Remove "${expense.title}"? This cannot be undone.',
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        if (recurring) ...[
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'one'),
            child: const Text('Only this month',
                style: TextStyle(color: AppColors.error)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'future'),
            child: const Text('This and future months',
                style: TextStyle(color: AppColors.error)),
          ),
        ] else
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'one'),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
      ],
    ),
  );
  final hid = ref.read(householdIdProvider);
  if (choice == null || hid == null || !context.mounted) return;
  final repo = ref.read(budgetRepoProvider);
  writeInBackground(context, repo.skip(hid, expense));
  if (choice == 'future') {
    writeInBackground(
      context,
      repo.endTemplate(
          hid, expense.templateId!, MonthId.shift(expense.monthId, -1)),
    );
  }
}
