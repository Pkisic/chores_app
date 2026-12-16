import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/features/schedule/state/week_providers.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/features/schedule/state/week_providers.dart';
import 'package:chores/repositories/repositories.dart';
import 'package:chores/shared/constants.dart';
import 'package:chores/shared/week.dart';
import 'package:chores/features/schedule/views/widgets/week_navigator.dart';

/// Bottom sheet for creating / editing a schedule entry.
class ScheduleFormSheet extends ConsumerStatefulWidget {
  final ChoreSchedule? schedule;

  /// Week a new one-off entry goes to by default (the week being viewed).
  final String initialWeekId;

  const ScheduleFormSheet({
    super.key,
    this.schedule,
    required this.initialWeekId,
  });

  @override
  ConsumerState<ScheduleFormSheet> createState() => _ScheduleFormSheetState();
}

class _ScheduleFormSheetState extends ConsumerState<ScheduleFormSheet> {
  String? _selectedChoreId;
  String? _selectedPersonId;
  Set<int> _selectedDays = {};
  bool _recurring = true;
  late String _weekId = widget.initialWeekId;
  bool _saving = false;

  bool get _isEditing => widget.schedule != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _selectedChoreId = widget.schedule!.choreId;
      _selectedPersonId = widget.schedule!.personId;
      _selectedDays = widget.schedule!.days.toSet();
      _recurring = widget.schedule!.recurring;
      _weekId = widget.schedule!.weekId ?? widget.initialWeekId;
    }
  }

  Future<void> _save() async {
    if (_selectedChoreId == null ||
        _selectedPersonId == null ||
        _selectedDays.isEmpty) {
      return;
    }

    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    setState(() {
      _saving = true;
    });

    final repo = ref.read(scheduleRepoProvider);
    final currentWeek = ref.read(currentWeekIdProvider);
    final schedule = ChoreSchedule(
      id: widget.schedule?.id ?? '',
      choreId: _selectedChoreId!,
      personId: _selectedPersonId!,
      days: _selectedDays.toList()..sort(),
      recurring: _recurring,
      weekId: _recurring ? null : _weekId,
      fromWeekId: _recurring ? currentWeek : null,
    );

    final messenger = ScaffoldMessenger.of(context);
    var result = ScheduleEditResult.updatedInPlace;
    final old = widget.schedule;
    if (old != null && old.recurring) {
      void fail(Object e) => messenger.showSnackBar(
          SnackBar(content: Text('Something went wrong: $e')));
      try {
        result = await repo.editRecurring(hid, old, schedule,
            currentWeekId: currentWeek, onError: fail);
      } catch (e) {
        fail(e);
        if (mounted) setState(() => _saving = false);
        return;
      }
      if (result == ScheduleEditResult.notEditable) {
        final ending = old.untilWeekId == currentWeek;
        messenger.showSnackBar(SnackBar(
            content: Text(ending
                ? "This entry already changes from next week. Edit next week's entry instead."
                : "This entry has ended and can't be edited.")));
        if (mounted) Navigator.pop(context);
        return;
      }
    } else {
      // Don't await the server ack: offline it never arrives. Firestore
      // applies the write locally at once.
      final write = old != null
          ? repo.updateSchedule(hid, schedule)
          : repo.addSchedule(hid, schedule);
      unawaited(write.then<void>((_) {}, onError: (Object e) {
        messenger.showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
      }));
    }

    if (result == ScheduleEditResult.fromNextWeek) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              "Changes apply from next week, this week's progress stays as it is.")));
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final choresAsync = ref.watch(choresProvider);
    final membersAsync = ref.watch(membersProvider);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
              _isEditing ? 'Edit Schedule' : 'New Schedule Entry',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),

            // ── Chore selector ─────────────────────────────
            const Text('Chore',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            choresAsync.when(
              data: (chores) {
                if (chores.isEmpty) {
                  return const Text(
                    'Add chores first!',
                    style: TextStyle(color: AppColors.textHint),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: chores.map((chore) {
                    final selected = _selectedChoreId == chore.id;
                    final color = ChoreColors.fromHex(chore.color);
                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(ChoreIcons.fromKey(chore.icon),
                              size: 16,
                              color: selected ? color : AppColors.textHint),
                          const SizedBox(width: 6),
                          Text(chore.name),
                        ],
                      ),
                      selected: selected,
                      selectedColor: color.withAlpha(40),
                      onSelected: (_) =>
                          setState(() => _selectedChoreId = chore.id),
                      side: selected
                          ? BorderSide(color: color, width: 1)
                          : BorderSide.none,
                    );
                  }).toList(),
                );
              },
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => Text(e.toString()),
            ),
            const SizedBox(height: 20),

            // ── Person selector ────────────────────────────
            const Text('Person',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            membersAsync.when(
              data: (members) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: members.map((member) {
                  final selected = _selectedPersonId == member.id;
                  return ChoiceChip(
                    label: Text(member.displayName),
                    selected: selected,
                    selectedColor: AppColors.accent.withAlpha(40),
                    onSelected: (_) =>
                        setState(() => _selectedPersonId = member.id),
                    side: selected
                        ? const BorderSide(
                            color: AppColors.accent, width: 1)
                        : BorderSide.none,
                  );
                }).toList(),
              ),
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => Text(e.toString()),
            ),
            const SizedBox(height: 20),

            // ── Day selector ───────────────────────────────
            const Text('Days',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (i) {
                final day = i + 1;
                final selected = _selectedDays.contains(day);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (selected) {
                        _selectedDays.remove(day);
                      } else {
                        _selectedDays.add(day);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary
                          : AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: selected
                          ? Border.all(
                              color: AppColors.primaryLight, width: 1.5)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        Weekdays.shortName(day).substring(0, 1),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : AppColors.textHint,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),

            // ── Recurring toggle ───────────────────────────
            // ListTile paints on the nearest Material, so the background
            // must be a Material rather than a decorated Container.
            Material(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Recurring weekly',
                      style: TextStyle(color: AppColors.textPrimary)),
                  subtitle: Text(
                      _recurring ? 'Repeats every week' : 'Only for one week',
                      style: const TextStyle(
                          color: AppColors.textHint, fontSize: 12)),
                  value: _recurring,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setState(() => _recurring = v),
                ),
              ),
            ),

            // ── Week picker (one-off entries only) ─────────
            if (!_recurring) ...[
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left,
                          color: AppColors.textPrimary),
                      tooltip: 'Previous week',
                      onPressed: () => setState(
                          () => _weekId = WeekId.shift(_weekId, -1)),
                    ),
                    Expanded(
                      child: Text(
                        weekLabel(_weekId, ref.watch(currentWeekIdProvider)),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right,
                          color: AppColors.textPrimary),
                      tooltip: 'Next week',
                      onPressed: () => setState(
                          () => _weekId = WeekId.shift(_weekId, 1)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),

            // ── Save button ────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: (_selectedChoreId != null &&
                        _selectedPersonId != null &&
                        _selectedDays.isNotEmpty &&
                        !_saving)
                    ? _save
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: AppColors.surfaceLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Text(
                        _isEditing ? 'Save Changes' : 'Add to Schedule',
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
    );
  }
}
