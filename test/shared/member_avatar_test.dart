import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/shared/widgets.dart';

void main() {
  testWidgets('tappable avatar: ink sits above the colour, tap fires',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: MemberAvatar(
              name: 'ana', color: Colors.teal, onTap: () => taps++),
        ),
      ),
    ));
    final ink = find.byType(InkWell);
    // the InkWell paints on the nearest Material: it must be the coloured one
    final material = tester.widget<Material>(
        find.ancestor(of: ink, matching: find.byType(Material)).first);
    expect(material.color, Colors.teal);
    expect(tester.getSize(find.byType(MemberAvatar)), const Size(44, 44));
    expect(find.text('A'), findsOneWidget);

    await tester.tap(ink);
    expect(taps, 1);
  });
}
