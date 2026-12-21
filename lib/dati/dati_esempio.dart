// SPDX-License-Identifier: GPL-3.0-or-later
/// Dati di esempio dei mockup (vedi `docs/FUNZIONI.md`), usati nei test e,
/// più avanti, come dimostrazione al primo avvio.
///
/// Sono inventati. Ottobre 2026 serve solo a creare i saldi di partenza e il
/// denaro già accantonato negli obiettivi; novembre 2026 riproduce le tabelle
/// dei mockup.
library;

import '../core/budget.dart';
import '../core/mese.dart';
import 'database.dart';
import 'nomi_esempio.dart';

const meseEsempio = Mese(2026, 11);

/// Id delle righe create, per nome, così i test possono ritrovarle.
class IdEsempio {
  final conti = <String, String>{};
  final categorie = <String, String>{};
}

Future<IdEsempio> caricaDatiEsempio(DatabaseDuckySaving db) {
  return db.transaction(() async {
    final id = IdEsempio();
    final ottobre = meseEsempio.precedente;

    // Conti
    var ordine = 0;
    for (final (nome, tipo) in [
      ('Conto corrente', TipoConto.corrente),
      ('Conto deposito', TipoConto.deposito),
      ('Contanti', TipoConto.contanti),
      ('Carta di credito', TipoConto.cartaDiCredito),
    ]) {
      id.conti[nome] = await db.creaConto(
        nomeEsempio(nome),
        tipo,
        ordine: ordine++,
      );
    }

    // Gruppi e categorie, con assegnato di ottobre e di novembre.
    // (gruppo, categoria, assegnato ottobre, assegnato novembre, obiettivo)
    final struttura = [
      ('Spese fisse', 'Affitto', 0, 75000, null),
      ('Spese fisse', 'Bollette', 0, 14000, null),
      ('Spese fisse', 'Internet e telefono', 0, 4500, null),
      ('Spese fisse', 'Abbonamenti', 0, 3000, null),
      ('Vita quotidiana', 'Spesa alimentare', 0, 40000, null),
      ('Vita quotidiana', 'Trasporti', 0, 9000, null),
      ('Vita quotidiana', 'Ristoranti e bar', 0, 12000, null),
      ('Vita quotidiana', 'Casa e igiene', 0, 5000, null),
      (
        'Obiettivi',
        'Fondo emergenze',
        600000,
        20000,
        const Obiettivo(importo: 900000),
      ),
      (
        'Obiettivi',
        'Vacanze estate',
        120000,
        15000,
        const Obiettivo(importo: 240000, scadenza: Mese(2027, 6)),
      ),
      (
        'Obiettivi',
        'Assicurazione auto',
        42000,
        6000,
        const Obiettivo(importo: 72000, scadenza: Mese(2027, 3)),
      ),
      ('Obiettivi', 'Regali di Natale', 15000, 8000, null),
    ];
    final gruppi = <String, String>{};
    for (final (gruppo, nome, ott, nov, obiettivo) in struttura) {
      final gruppoId = gruppi[gruppo] ??= await db.creaGruppo(
        nomeEsempio(gruppo),
        ordine: gruppi.length,
      );
      final categoriaId = await db.creaCategoria(
        gruppoId,
        nomeEsempio(nome),
        ordine: id.categorie.length,
        obiettivo: obiettivo,
        spesaFissa: gruppo == 'Spese fisse',
      );
      id.categorie[nome] = categoriaId;
      if (ott != 0) await db.assegna(categoriaId, ottobre, ott);
      await db.assegna(categoriaId, meseEsempio, nov);
    }

    final corrente = id.conti['Conto corrente']!;
    final deposito = id.conti['Conto deposito']!;
    final contanti = id.conti['Contanti']!;
    final carta = id.conti['Carta di credito']!;

    // Saldi di partenza: 7.770,00 €, tutti assegnati in ottobre.
    for (final (conto, importo) in [
      (corrente, 169000),
      (deposito, 600000),
      (contanti, 8000),
    ]) {
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 10, 1),
        importo: importo,
        beneficiario: 'Saldo iniziale',
        riconciliata: true,
        saldoIniziale: true,
      );
    }

    // Novembre: stipendio, prelievo e spese.
    await db.aggiungiTransazione(
      contoId: corrente,
      data: DateTime(2026, 11, 2),
      importo: 225500,
      beneficiario: nomeEsempio('Stipendio'),
      riconciliata: true,
    );
    await db.aggiungiTrasferimento(
      daContoId: corrente,
      aContoId: contanti,
      data: DateTime(2026, 11, 3),
      importo: 10000,
      nota: nomeEsempio('Prelievo bancomat'),
    );

    // (conto, giorno, importo, beneficiario, categoria, riconciliata)
    final spese = [
      (corrente, 3, 75000, 'Proprietario', 'Affitto', true),
      (corrente, 5, 9640, 'Fornitore energia', 'Bollette', true),
      (corrente, 6, 4490, 'Operatore telefonico', 'Internet e telefono', true),
      (carta, 7, 2798, 'Servizi in streaming', 'Abbonamenti', true),
      (corrente, 8, 11835, 'Supermercato', 'Spesa alimentare', true),
      (carta, 12, 13000, 'Supermercato', 'Spesa alimentare', false),
      (contanti, 13, 2000, 'Mercato rionale', 'Spesa alimentare', false),
      (corrente, 4, 2898, 'Abbonamento bus', 'Trasporti', true),
      (contanti, 9, 4000, 'Taxi', 'Trasporti', false),
      (carta, 14, 3552, 'Distributore', 'Trasporti', false),
      (contanti, 10, 3500, 'Bar del centro', 'Ristoranti e bar', false),
      (carta, 11, 5200, 'Pizzeria', 'Ristoranti e bar', false),
      (carta, 12, 2190, 'Drogheria', 'Casa e igiene', false),
      (carta, 15, 4500, 'Libreria', 'Regali di Natale', false),
    ];
    for (final (conto, giorno, importo, beneficiario, categoria, ok) in spese) {
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, giorno),
        importo: -importo,
        beneficiario: nomeEsempio(beneficiario),
        categoriaId: id.categorie[categoria],
        riconciliata: ok,
      );
    }

    return id;
  });
}
