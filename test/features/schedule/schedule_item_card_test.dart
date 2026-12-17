import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/schedule/state/timer_controller.dart';
import 'package:chores/features/schedule/state/week_board.dart';
import 'package:chores/features/schedule/state/week_providers.dart';
import 'package:chores/features/schedule/views/widgets/schedule_item_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

import '../../helpers.dart';

const ana = Color(0xFFFF6B6B);
const bob = Color(0xFF45B7D1);
final now = DateTime(2026, 10, 19, 10);

ScheduleItemView itemView({
  String assignee = 'ana',
  WeekItemStatus status = WeekItemStatus.open,
  String? completedBy,
  Map<String, int> byPerson = const {},
  List<TimeLog> running = const [],
  bool repeatable = false,
}) => ScheduleItemView(
  slot: slot(assignedPersonId: assignee),
  schedule: ChoreSchedule(
    id: 's1',
    choreId: 'c1',
    personId: assignee,
    days: const [1],
    recurring: true,
  ),
  chore: Chore(
    id: 'c1',
    name: 'Dishes',
    color: '#FF6B6B',
    icon: 'cleaning_services',
    durationEstimate: 10,
    repeatable: repeatable,
  ),
  status: status,
  completedBy: completedBy,
  loggedSeconds: byPerson.values.fold(0, (a, b) => a + b),
  secondsByPerson: byPerson,
  runningLogs: running,
  logs: running,
);

TimeLog runningLog(String personId) => TimeLog(
  id: 'l1',
  itemId: slot().itemId,
  weekId: '2026-W43',
  scheduleId: 's1',
  day: 1,
  choreId: 'c1',
  personId: personId,
  source: TimeLogSource.timer,
  startedAt: Timestamp.fromDate(now.subtract(const Duration(minutes: 12))),
);

Member member(String id, String name, {bool left = false}) => Member(
  id: id,
  displayName: name,
  joinedAt: Timestamp(1, 0),
  leftAt: left ? Timestamp(2, 0) : null,
);

final members = {
  'ana': member('ana', 'Ana'),
  'bob': member('bob', 'Bob'),
  'cy': member('cy', 'Cy', left: true),
};

class FakeController extends TimerController {
  FakeController(super.ref);
  final completed = <ScheduleSlot>[];
  final started = <ScheduleSlot>[];

  @override
  Future<void> start(ScheduleSlot slot) async => started.add(slot);

  @override
  Future<void> complete(ScheduleSlot slot) async => completed.add(slot);
}

late FakeController controller;

Future<void> pumpCard(
  WidgetTester tester,
  ScheduleItemView view, {
  VoidCallback? onDelete,
  List<PointEntry> points = const [],
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentMemberIdProvider.overrideWithValue('ana'),
        memberColorsProvider.overrideWithValue({'ana': ana, 'bob': bob}),
        clockProvider.overrideWithValue(() => now),
        tickProvider.overrideWith((ref) => const Stream.empty()),
        pointEntriesProvider.overrideWith((ref) => Stream.value(points)),
        timerControllerProvider.overrideWith(
          (ref) => controller = FakeController(ref),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: ScheduleItemCard(
            view: view,
            board: WeekBoard(
              weekId: '2026-W43',
              days: const {},
              members: members,
            ),
            onEdit: () {},
            onDelete: onDelete ?? () {},
          ),
        ),
      ),
    ),
  );
}

Color? outlineOf(WidgetTester tester, Finder tooltip) {
  final button = tester.widget<IconButton>(
    find.ancestor(of: tooltip, matching: find.byType(IconButton)),
  );
  return button.style?.side?.resolve(const {})?.color;
}

void main() {
  Future<int> pumpAndSwipe(WidgetTester tester, String button) async {
    var deleted = 0;
    await pumpCard(tester, itemView(), onDelete: () => deleted++);
    await tester.drag(find.text('Dishes'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete schedule?'), findsOneWidget);
    expect(
      find.text(
        'Remove "Dishes" from every week? Its logged time stays in History.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
    return deleted;
  }

  testWidgets('Cancel keeps the entry', (tester) async {
    expect(await pumpAndSwipe(tester, 'Cancel'), 0);
    expect(find.text('Dishes'), findsOneWidget);
  });

  testWidgets('Delete calls onDelete once', (tester) async {
    expect(await pumpAndSwipe(tester, 'Delete'), 1);
    expect(
      find.text('Dishes'),
      findsOneWidget,
      reason: 'card stays until the parent rebuilds without it',
    );
  });

  testWidgets('an assignee who left shows Left next to the name', (
    tester,
  ) async {
    await pumpCard(tester, itemView(assignee: 'cy'));
    expect(find.text('Cy, est. 10 min'), findsOneWidget);
    expect(find.text('Left'), findsOneWidget);
  });

  testWidgets('open: quiet card, play button outlined in the assignee colour', (
    tester,
  ) async {
    await pumpCard(tester, itemView(assignee: 'bob'));
    expect(find.text('Bob, est. 10 min'), findsOneWidget);
    final play = find.byTooltip('Start timer for Dishes');
    expect(play, findsOneWidget);
    expect(outlineOf(tester, play), bob);
    expect(find.text('Running'), findsNothing);
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('my own assignment reads "You"', (tester) async {
    await pumpCard(tester, itemView());
    expect(find.text('You, est. 10 min'), findsOneWidget);
  });

  testWidgets('running: filled with the runner colour, timer, Pause and Done', (
    tester,
  ) async {
    await pumpCard(
      tester,
      itemView(assignee: 'bob', running: [runningLog('ana')]),
    );
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    final done = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(done.style?.backgroundColor?.resolve(const {}), Colors.white);
    expect(
      done.style?.foregroundColor?.resolve(const {}),
      AppColors.background,
    );

    final card = tester.widget<Container>(
      find.byKey(const Key('running-card')),
    );
    final gradient =
        (card.decoration as BoxDecoration).gradient as LinearGradient;
    expect(gradient.colors.first, ana, reason: 'runner, not assignee');
    final title = tester.widget<Text>(find.text('Dishes'));
    expect(
      title.style?.color,
      AppColors.background,
      reason: 'dark text keeps 4.5:1 on light member colours',
    );
  });

  testWidgets('running by someone else offers to join instead of Pause', (
    tester,
  ) async {
    await pumpCard(tester, itemView(running: [runningLog('bob')]));
    expect(find.text('Bob running'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsNothing);
    expect(find.byTooltip('Start my timer'), findsOneWidget);
    final card = tester.widget<Container>(
      find.byKey(const Key('running-card')),
    );
    final gradient =
        (card.decoration as BoxDecoration).gradient as LinearGradient;
    expect(gradient.colors.first, bob);
  });

  testWidgets('done: struck title, completer name and time in their colour', (
    tester,
  ) async {
    await pumpCard(
      tester,
      itemView(
        status: WeekItemStatus.done,
        completedBy: 'bob',
        byPerson: {'bob': 34 * 60},
      ),
    );
    final title = tester.widget<Text>(find.text('Dishes'));
    expect(title.style?.decoration, TextDecoration.lineThrough);
    final sub = tester.widget<Text>(find.text('Bob, 34 min'));
    expect(sub.style?.color, bob);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.byTooltip('Start timer for Dishes'), findsNothing);
    expect(find.byTooltip('Start Dishes again'), findsNothing);
  });

  testWidgets('done and repeatable: the timer can start again', (tester) async {
    await pumpCard(
      tester,
      itemView(
        status: WeekItemStatus.done,
        completedBy: 'ana',
        repeatable: true,
      ),
    );
    await tester.tap(find.byTooltip('Start Dishes again'));
    await tester.pump();
    expect(controller.started, hasLength(1));
  });

  testWidgets('done with points: +N in the earner colour, not the completer', (
    tester,
  ) async {
    await pumpCard(
      tester,
      itemView(
        status: WeekItemStatus.done,
        completedBy: 'bob',
        byPerson: {'bob': 34 * 60},
      ),
      points: [
        PointEntry(
          id: PointEntry.itemDocId(slot().itemId),
          personId: 'ana', // completed it; Bob added time later
          points: 3,
          choreId: 'c1',
          choreName: 'Dishes',
          source: PointSource.item,
          itemId: slot().itemId,
          weekId: '2026-W43',
          at: now,
        ),
      ],
    );
    await tester.pump();
    final sub = tester.widget<Text>(find.text('Bob, 34 min · +3'));
    expect(sub.style?.color, bob);
    final plus = (sub.textSpan! as TextSpan).children!.single as TextSpan;
    expect(plus.text, ' · +3');
    expect(plus.style?.color, ana);
  });

  testWidgets('a repeated item shows its total: item entry plus repeats', (
    tester,
  ) async {
    PointEntry e(String id, PointSource source) => PointEntry(
          id: id,
          personId: 'ana',
          points: 2,
          choreId: 'c1',
          choreName: 'Dishes',
          source: source,
          itemId: slot().itemId,
          weekId: '2026-W43',
          at: now,
        );
    await pumpCard(
      tester,
      itemView(
        status: WeekItemStatus.done,
        completedBy: 'ana',
        byPerson: {'ana': 10 * 60},
      ),
      points: [
        e(PointEntry.itemDocId(slot().itemId), PointSource.item),
        e('x1', PointSource.extra),
        PointEntry(
          id: 'x2', // another item's repeat: not counted
          personId: 'ana',
          points: 9,
          choreId: 'c1',
          choreName: 'Dishes',
          source: PointSource.extra,
          itemId: 'other',
          weekId: '2026-W43',
          at: now,
        ),
      ],
    );
    await tester.pump();
    expect(find.textContaining('· +4'), findsOneWidget);
  });

  testWidgets('paused card with time can be completed without a timer', (
    tester,
  ) async {
    await pumpCard(tester, itemView(byPerson: {'ana': 300}));
    expect(find.text('You, est. 10 min · 5 min so far'), findsOneWidget);
    final done = find.byTooltip('Done');
    expect(done, findsOneWidget);
    expect(tester.getSize(done).height, greaterThanOrEqualTo(44));
    await tester.tap(done);
    await tester.pump();
    expect(controller.completed, hasLength(1));

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    expect(controller.completed, hasLength(2));
  });

  testWidgets('an open card without time has no Done but the menu completes', (
    tester,
  ) async {
    await pumpCard(tester, itemView());
    expect(find.byTooltip('Done'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Complete'), findsOneWidget);
  });
}
