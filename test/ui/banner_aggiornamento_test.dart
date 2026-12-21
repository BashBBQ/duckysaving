// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/aggiornamento/aggiornamento.dart';
import 'package:duckysaving/ui/banner_aggiornamento.dart';
import 'package:material_ui/material_ui.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

Widget _app(ControlloAggiornamento? c, {Future<void> Function()? piuTardi}) =>
    MaterialApp(
      locale: Locale('it'),
      localizationsDelegates: delegatiLocalizzazione,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: BannerAggiornamento(
          controllo: c,
          piuTardi: piuTardi ?? () async {},
          child: const Text('contenuto'),
        ),
      ),
    );

void main() {
  testWidgets('con aggiornamento mostra l\'avviso; "Più tardi" lo nasconde', (
    t,
  ) async {
    var rimandato = 0;
    await t.pumpWidget(
      _app(
        () async => Aggiornamento(
          versione: '0.1.3',
          pagina: Uri.parse('https://bashbbq.github.io/duckysaving/'),
          note: 'Correzioni',
        ),
        piuTardi: () async => rimandato++,
      ),
    );
    await t.pump();
    expect(find.text('È disponibile la versione 0.1.3'), findsOneWidget);
    expect(find.text('Correzioni'), findsOneWidget);
    expect(find.text('Scarica'), findsOneWidget);
    await t.tap(find.text('Più tardi'));
    await t.pump();
    expect(find.byKey(const Key('aggiorna-app')), findsNothing);
    expect(rimandato, 1);
    expect(find.text('contenuto'), findsOneWidget);
  });

  testWidgets('senza aggiornamento o senza controllo non mostra nulla', (
    t,
  ) async {
    await t.pumpWidget(_app(() async => null));
    await t.pump();
    expect(find.byKey(const Key('aggiorna-app')), findsNothing);
    await t.pumpWidget(_app(null));
    expect(find.text('contenuto'), findsOneWidget);
  });

  testWidgets('ricontrolla quando l\'app torna in primo piano', (t) async {
    Aggiornamento? disponibile;
    await t.pumpWidget(_app(() async => disponibile));
    await t.pump();
    expect(find.byKey(const Key('aggiorna-app')), findsNothing);
    disponibile = Aggiornamento(
      versione: '0.1.4',
      pagina: Uri.parse('https://bashbbq.github.io/duckysaving/'),
    );
    for (final stato in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(stato);
    }
    await t.pump();
    expect(find.text('È disponibile la versione 0.1.4'), findsOneWidget);
  });

  testWidgets('l\'interruttore salva la scelta', (t) async {
    ImpostazioniAggiornamento.provaImposta(const PreferenzeAggiornamento());
    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: InterruttoreAggiornamenti()),
      ),
    );
    await t.pump();
    expect(find.text('Controlla aggiornamenti'), findsOneWidget);
    await t.tap(find.byKey(const Key('interruttore-aggiornamenti')));
    await t.pump();
    expect((await ImpostazioniAggiornamento.leggi()).attivo, isFalse);
  });

  testWidgets('mostra versione e build installate', (t) async {
    PackageInfo.setMockInitialValues(
      appName: 'DuckySaving',
      packageName: 'duckysaving',
      version: '1.2.3',
      buildNumber: '4',
      buildSignature: '',
    );
    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: VersioneApp()),
      ),
    );
    await t.pump();
    expect(find.text('Versione 1.2.3 (build 4)'), findsOneWidget);
  });
}
