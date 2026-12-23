// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Passi delle migrazioni di [DatabaseDuckySaving].
extension MigrazioniDatabase on DatabaseDuckySaving {
  /// Schema 20: le colonne-giorno passano dal formato vecchio
  /// (`2027-01-01T00:00:00.000 +01:00`) a `AAAA-MM-GG`, le prime 10 lettere,
  /// che sono già il giorno scelto. Prima una copia verificata del file; poi
  /// tutto in una transazione, con i trigger della sincronizzazione fermi
  /// come in `_applica`: ogni dispositivo converte da sé i propri dati, e
  /// nulla parte verso gli altri. Si può rifare: tocca solo i testi lunghi.
  Future<void> _soloGiorni(int da) async {
    await _copiaPrimaDelloSchema20(da);
    final sinc = (await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'sinc_info'",
    ).get()).isNotEmpty;
    await transaction(() async {
      if (sinc) {
        await customStatement(
          "INSERT INTO sinc_info (chiave, valore) VALUES ('applica', '1') "
          'ON CONFLICT (chiave) DO UPDATE SET valore = excluded.valore',
        );
      }
      for (final MapEntry(key: tabella, value: colonne)
          in _colonneGiorno.entries) {
        for (final c in colonne) {
          await customStatement(
            'UPDATE $tabella SET $c = substr($c, 1, 10) WHERE length($c) > 10',
          );
        }
      }
      if (sinc) {
        await customStatement("DELETE FROM sinc_info WHERE chiave = 'applica'");
      }
    });
  }

  /// Copia del database prima dello schema 20, in
  /// `backup/<file>/prima-dello-schema-20.sqlite` accanto al file: non
  /// rientra nei backup giornalieri e non si cancella da sola. Si verifica
  /// (integrità, versione, righe) prima di toccare i dati; se non riesce la
  /// migrazione si ferma. Un budget protetto resta cifrato con la stessa
  /// chiave. Se la copia c'è già (tentativo interrotto), si tiene quella.
  Future<void> _copiaPrimaDelloSchema20(int da) async {
    final file = (await customSelect(
      "SELECT file FROM pragma_database_list WHERE name = 'main'",
    ).getSingle()).read<String>('file');
    if (file.isEmpty) return; // Database in memoria.
    final origine = File(file);
    final nome = origine.uri.pathSegments.last.replaceFirst(
      RegExp(r'\.sqlite$'),
      '',
    );
    final cartella = Directory('${origine.parent.path}/backup/$nome');
    final copia = File('${cartella.path}/prima-dello-schema-20.sqlite');
    if (copia.existsSync()) return;
    cartella.createSync(recursive: true);
    final temporaneo = File('${copia.path}.tmp');
    if (temporaneo.existsSync()) temporaneo.deleteSync();
    var collegata = false;
    try {
      await customStatement('VACUUM INTO ?', [temporaneo.path]);
      await customStatement('ATTACH DATABASE ? AS copia', [temporaneo.path]);
      collegata = true;
      final controllo = await customSelect('PRAGMA copia.quick_check')
          .getSingle();
      final versione = await customSelect('PRAGMA copia.user_version')
          .getSingle();
      if (controllo.data.values.single != 'ok' ||
          versione.data.values.single != da) {
        throw StateError('Copia prima dello schema 20 non valida.');
      }
      for (final tabella in _colonneGiorno.keys) {
        final n = await customSelect(
          'SELECT (SELECT count(*) FROM main.$tabella) AS a, '
          '(SELECT count(*) FROM copia.$tabella) AS b',
        ).getSingle();
        if (n.read<int>('a') != n.read<int>('b')) {
          throw StateError('Copia prima dello schema 20 incompleta.');
        }
      }
      await customStatement('DETACH DATABASE copia');
      collegata = false;
      temporaneo.renameSync(copia.path);
    } catch (_) {
      if (collegata) await customStatement('DETACH DATABASE copia');
      if (temporaneo.existsSync()) temporaneo.deleteSync();
      rethrow;
    }
  }
}

/// Colonne-giorno (`giorno.dart`) per tabella. Le altre date sono istanti.
const _colonneGiorno = {
  'transazioni': ['data'],
  'ricorrenze': ['inizio', 'fine'],
  'scadenze_in_attesa': ['data'],
  'movimenti_da_abbinare': ['data'],
  'storico_banca': ['data'],
  'collegamenti_banca': ['data_inizio'],
};
