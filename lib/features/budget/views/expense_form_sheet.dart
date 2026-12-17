import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/month.dart';
import 'package:chores/features/budget/views/expense_actions.dart';

/// Bottom sheet form for adding an expense (one-off or monthly) or editing
/// one month's expense.
class ExpenseFormSheet extends ConsumerStatefulWidget {
  final Expense? expense; // null = create mode

  const ExpenseFormSheet({super.key, this.expense});

  @override
  ConsumerState<ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends ConsumerState<ExpenseFormSheet> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _dueDate;
  bool _recurring = false;
  String? _error;

  Expense? get _editing => widget.expense;

  @override
  void initState() {
    super.initState();
    final e = _editing;
    _title = TextEditingController(text: e?.title ?? '');
    _amount = TextEditingController(
      text: e == null ? '' : (e.amountCents / 100).toStringAsFixed(2),
    );
    _note = TextEditingController(text: e?.note ?? '');
    _dueDate = e?.dueDate.toDate() ?? ref.read(clockProvider)();
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    // A monthly bill's instance belongs to its month, so its date stays there.
    final month = _editing?.templateId != null ? _editing!.monthId : null;
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: month == null ? DateTime(2020) : MonthId.startOf(month),
      lastDate: month == null
          ? DateTime(2100)
          : MonthId.startOf(
              MonthId.shift(month, 1),
            ).subtract(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final cents = parseCents(_amount.text);
    if (title.isEmpty || cents == null) {
      setState(
        () => _error = title.isEmpty
            ? 'Enter a title'
            : 'Enter an amount, e.g. 6500,00',
      );
      return;
    }
    final e = _editing;
    final templateId = e?.templateId;
    var future = false;
    if (templateId != null) {
      final choice = await askRecurringScope(
        context,
        title: 'Save changes?',
        message: '"${e!.title}" repeats every month.',
      );
      if (choice == null || !mounted) return;
      future = choice;
    }
    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    final repo = ref.read(budgetRepoProvider);
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final due = DateTime(_dueDate.year, _dueDate.month, _dueDate.day);

    final Future<void> write;
    if (_recurring && e == null) {
      write = repo.addTemplate(
        hid,
        ExpenseTemplate(
          id: '',
          title: title,
          estimateCents: cents,
          dueDay: due.day,
          startMonth: MonthId.of(due),
        ),
      );
    } else {
      final expense = Expense(
        id: e?.id ?? '',
        // A recurring instance's id is tied to its month, so it keeps it.
        monthId: templateId != null ? e!.monthId : MonthId.of(due),
        title: title,
        amountCents: cents,
        status: e?.status ?? ExpenseStatus.unpaid,
        dueDate: Timestamp.fromDate(due),
        paidDate: e?.paidDate,
        note: note,
        templateId: templateId,
        estimateCents: e?.estimateCents,
      );
      if (_recurring) {
        // An edited one-off that now repeats every month.
        write = repo.makeRecurring(hid, expense);
      } else if (templateId == null) {
        write = repo.addOneOff(hid, expense);
      } else if (!future) {
        write = repo.upsertInstance(hid, expense);
      } else {
        final batch = ref.read(firestoreProvider).batch();
        await repo.upsertInstance(hid, expense, batch: batch);
        await repo.updateTemplate(
          hid,
          templateId,
          title: title,
          estimateCents: cents,
          dueDay: due.day,
          batch: batch,
        );
        write = batch.commit();
      }
    }
    if (!mounted) return;
    writeInBackground(context, write);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = _editing != null;
    // Material, not a coloured Container: the ListTiles paint ink on it.
    return Material(
      color: AppColors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          left: 20,
          right: 20,
          top: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textHint,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                editing ? 'Edit Expense' : 'New Expense',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _title,
                maxLength: 80,
                decoration: const InputDecoration(hintText: 'Title'),
                style: const TextStyle(color: AppColors.textPrimary),
                textCapitalization: TextCapitalization.sentences,
                autofocus: !editing,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  hintText: _recurring ? 'Estimated amount' : 'Amount',
                ),
                style: const TextStyle(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.event,
                  color: AppColors.textSecondary,
                ),
                title: Text(
                  _recurring
                      ? 'Every month on day ${_dueDate.day}'
                      : 'Due ${DateFormat('MMM d, y').format(_dueDate)}',
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
                onTap: _pickDate,
              ),
              // Templates have no note; it belongs to one month's bill.
              if (!_recurring)
                TextField(
                  controller: _note,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'Note (optional)',
                  ),
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              // A monthly bill is stopped from its menu, not here.
              if (_editing?.templateId == null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Recurring monthly',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  value: _recurring,
                  activeThumbColor: AppColors.accent,
                  onChanged: (v) => setState(() => _recurring = v),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    editing ? 'Save Changes' : 'Add Expense',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
