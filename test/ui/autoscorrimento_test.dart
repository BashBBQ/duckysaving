// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:duckysaving/ui/budget/autoscorrimento.dart';

void main() {
  testWidgets('trascinando vicino al bordo inferiore la lista scorre', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AutoscorrimentoTrascinamento(
            controller: controller,
            child: SingleChildScrollView(
              controller: controller,
              child: Builder(
                builder: (context) => ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: 40,
                  itemBuilder: (context, i) => ReorderableDragStartListener(
                    key: ValueKey(i),
                    index: i,
                    child: SizedBox(height: 56, child: Text('voce $i')),
                  ),
                  onReorderStart: (_) =>
                      AutoscorrimentoTrascinamento.di(context)?.value = true,
                  onReorderEnd: (_) =>
                      AutoscorrimentoTrascinamento.di(context)?.value = false,
                  onReorderItem: (_, _) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(controller.offset, 0);
    final gesto = await tester.startGesture(
      tester.getCenter(find.text('voce 0')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await gesto.moveTo(
      Offset(
        400,
        tester.view.physicalSize.height / tester.view.devicePixelRatio - 10,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.offset, greaterThan(0));
    await gesto.up();
    await tester.pumpAndSettle();
    final fermo = controller.offset;
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.offset, fermo);
  });
}
