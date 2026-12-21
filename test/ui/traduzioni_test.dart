// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Set<String> _chiavi(String lingua) => (jsonDecode(
  File('lib/l10n/app_$lingua.arb').readAsStringSync(),
) as Map<String, dynamic>).keys.where((k) => !k.startsWith('@')).toSet();

void main() {
  test('it e en hanno le stesse chiavi', () {
    expect(_chiavi('en'), _chiavi('it'));
  });

  test('le due lingue sono caricate', () async {
    final it = await AppLocalizations.delegate.load(const Locale('it'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(it.benvenutoTitolo, 'Benvenuto in DuckySaving');
    expect(en.benvenutoTitolo, 'Welcome to DuckySaving');
    expect(en.benvenutoBudget('Casa'), 'Budget "Casa"');
    expect(
      en.riempiConferma('Dic', 'x', 1, '5'),
      contains('1 category changes'),
    );
    expect(AppLocalizations.supportedLocales, hasLength(2));
  });

  test('Budget: termini approvati e plurali in inglese', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(en.daAssegnare, 'To be assigned');
    expect(en.assegnatoInEccesso, 'Over-assigned');
    expect(en.avvisoRicorrentiTitolo(1), '1 recurring transaction to confirm');
    expect(en.avvisoRicorrentiTitolo(3), '3 recurring transactions to confirm');
    expect(en.promemoriaNegative(3), '3 categories in the red');
    expect(en.nTransazioni(1), '1 transaction');
  });

  test('Transazioni: termini approvati e plurali in inglese', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(en.beneficiario, 'Payee');
    expect(en.divisaBreve, 'Split');
    expect(en.tipoTrasferimento, 'Transfer');
    expect(en.conto, 'Account');
    expect(
      en.rinominaBeneficiarioTesto('A', 'B', 1),
      'You changed “A” to “B”. Another transaction has the old name.',
    );
    expect(en.rinominaBeneficiarioTesto('A', 'B', 4), contains('4 other'));
  });

  test('Ricorrenti e Banche: termini e plurali in inglese', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(en.ricTitolo, 'Recurring');
    expect(en.freqMensile, 'Every month');
    expect(en.ricAttive(1), '1 active');
    expect(en.ricAttive(3), '3 active');
    expect(en.sezioneBanche, 'Banks');
    expect(
      en.bnAvvisoConsenso(en.bnAvvisoScaduto('ING')),
      'Consent expired: ING',
    );
    expect(en.bnNuoviMovimenti(0), 'no new transactions');
    expect(en.bnGiorniPrima(2), '2 days before the bank');
  });

  test('Sincronizzazione: testi e plurali in inglese', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(en.sncSincronizzaBudget('Casa'), 'Sync "Casa"');
    expect(en.sncContieneBudget(1), 'Contains 1 shared budget');
    expect(en.sncContieneBudget(2), 'Contains 2 shared budgets');
    expect(en.sncOggiAlle('9:05'), 'today at 9:05');
    expect(en.sncLuceInAttesa, 'waiting to upload or download');
  });
}
