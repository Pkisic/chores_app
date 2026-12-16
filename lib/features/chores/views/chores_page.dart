import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/constants.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/widgets.dart';
import 'package:chores/features/chores/views/chore_form_sheet.dart';
import 'package:chores/features/profile/views/profile_page.dart';
import 'package:chores/features/schedule/state/timer_controller.dart';

class ChoresPage extends ConsumerWidget {
  const ChoresPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choresAsync = ref.watch(choresProvider);
    final householdAsync = ref.watch(householdProvider);

    final code = householdAsync.value?.inviteCode;

    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            title: 'Chores',
            actions: const [_ProfileButton()],
            bottom: code == null ? null : _InviteCard(code: code),
          ),

          Expanded(
            child: choresAsync.when(
              data: (chores) {
                if (chores.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.cleaning_services_outlined,
                            size: 64,
                            color: AppColors.textHint.withAlpha(100)),
                        const SizedBox(height: 16),
                        const Text(
                          'No chores yet.\nTap + to add one!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return _ChoreGrid(chores: chores);
              },
              loading: () => const LoadingIndicator(),
              error: (e, _) => ErrorDisplay(message: e.toString()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'add_chore',
        tooltip: 'Add chore',
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onPressed: () => _openChoreForm(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

void _openChoreForm(BuildContext context, {Chore? chore}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ChoreFormSheet(chore: chore),
  );
}

/// The household's invite code with a Copy button.
class _InviteCard extends StatelessWidget {
  final String code;
  const _InviteCard({required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Invite code for your household',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  code,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                    color: AppColors.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invite code copied')));
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              side: const BorderSide(color: AppColors.accent, width: 1.5),
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              textStyle:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            child: const Text('Copy'),
          ),
        ],
      ),
    );
  }
}

/// Two columns on phones, more from 700 dp wide.
class _ChoreGrid extends StatelessWidget {
  final List<Chore> chores;
  const _ChoreGrid({required this.chores});

  @override
  Widget build(BuildContext context) {
    final n = chores.length;
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final columns = w < 700 ? 2 : w ~/ 233; // 3 from 700 dp, then wider

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              '$n ${n == 1 ? 'chore' : 'chores'}. '
              'Tap one to edit, swipe left to delete.',
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          for (var i = 0; i < n; i += columns)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              // equal heights per row, whatever the name length
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: 10),
                      Expanded(
                        child: j < n
                            ? _ChoreTile(chore: chores[j])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// My initial in my colour; opens Profile.
class _ProfileButton extends ConsumerWidget {
  const _ProfileButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final members = ref.watch(membersProvider).value ?? const <Member>[];
    final name = members.where((m) => m.id == me).firstOrNull?.displayName;
    final color = ref.watch(memberColorsProvider)[me] ?? AppColors.primary;
    void open() => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()));
    // excludeSemantics drops the InkWell's tap, so screen readers need it here.
    return Semantics(
      button: true,
      label: 'Profile',
      onTap: open,
      excludeSemantics: true,
      child: MemberAvatar(name: name ?? '', color: color, onTap: open),
    );
  }
}

class _ChoreTile extends ConsumerWidget {
  final Chore chore;
  const _ChoreTile({required this.chore});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = ChoreColors.fromHex(chore.color);
    final icon = ChoreIcons.fromKey(chore.icon);
    final radius = BorderRadius.circular(20);

    return Dismissible(
      key: ValueKey(chore.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: AppColors.error.withAlpha(60),
          borderRadius: radius,
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.error),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) {
        final hid = ref.read(householdIdProvider);
        if (hid != null) {
          ref.read(choreRepoProvider).deleteChore(hid, chore.id);
        }
      },
      child: Material(
        color: AppColors.card,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openChoreForm(context, chore: chore),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 118),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withAlpha(46),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    chore.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatPts(chore.points),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent,
                    ),
                  ),
                  Text(
                    'About ${chore.durationEstimate} min',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (chore.repeatable && chore.points > 0) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => _didItAgain(context, ref),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: color,
                        side: BorderSide(color: color, width: 1.5),
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        textStyle: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      child: const Text('Did it again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Fire-and-forget: offline the server ack never comes.
  void _didItAgain(BuildContext context, WidgetRef ref) {
    final messenger = ScaffoldMessenger.of(context);
    unawaited(ref
        .read(timerControllerProvider)
        .didItAgain(chore)
        .then<void>((_) {}, onError: (Object e) {
      messenger.showSnackBar(
          SnackBar(content: Text('Something went wrong: $e')));
    }));
    messenger.showSnackBar(SnackBar(
        content: Text('+${formatPoints(chore.points)}')));
  }

  Future<bool?> _confirmDelete(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete chore?',
            style: TextStyle(color: AppColors.textPrimary)),
        content: Text(
          'Remove "${chore.name}"? This cannot be undone.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}
