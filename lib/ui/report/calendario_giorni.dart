/// Calendario del mese nel Report: ogni giorno con la sua spesa e il
/// semaforo; toccando un giorno se ne vedono le transazioni; toccando una
/// transazione se ne apre il dettaglio.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../core/semaforo.dart';
import '../../dati/database.dart';
import '../dialoghi.dart' show apriNuovaTransazione;
import '../formati.dart';
import '../selettore_mese.dart';
import '../stato_app.dart' show Osserva, StatoApp;
import '../tema.dart';
import '../transazioni/schermata_transazioni.dart' show testiRiga;

const _giorniSettimana = ['lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom'];

class CalendarioGiorni extends StatefulWidget {
  const CalendarioGiorni({super.key, required this.mese, this.oggi});

  final Mese mese;

  /// Per i test; di norma la data di oggi.
  final DateTime? oggi;

  @override
  State<CalendarioGiorni> createState() => _CalendarioGiorniState();
}

class _CalendarioGiorniState extends State<CalendarioGiorni> {
  int? _giorno;

  @override
  void didUpdateWidget(CalendarioGiorni vecchio) {
    super.didUpdateWidget(vecchio);
    if (vecchio.mese != widget.mese) _giorno = null;
  }

  @override
  Widget build(BuildContext context) {
    final filtro = StatoApp.di(context).filtroReport;
    return Osserva(
      chiave: (widget.mese, filtro),
      carica: (db) =>
          db.calendarioDelMese(widget.mese, oggi: widget.oggi, filtro: filtro),
      builder: (context, dati) {
        final cal = dati.calendario;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Griglia(
              calendario: cal,
              scelto: _giorno,
              onTap: (g) => setState(() => _giorno = g == _giorno ? null : g),
            ),
            const SizedBox(height: 12),
            Text(
              cal.giorniContati == 0
                  ? 'Mese futuro: i colori compariranno con le spese.'
                  : 'Media giornaliera della spesa variabile: '
                        '${formattaImporto(cal.media, conValuta: true)}. '
                        'Verde fino alla media, giallo fino al doppio, rosso '
                        'oltre. Le categorie segnate come spesa fissa (si '
                        'cambia toccando la categoria nel Budget) non contano '
                        'per i colori.',
              style: stile(dimensione: 12, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 12),
            if (_giorno == null)
              Text(
                'Tocca un giorno per vederne le transazioni.',
                style: stile(colore: Colori.testoTenue),
              )
            else
              _TransazioniGiorno(
                data: DateTime(widget.mese.anno, widget.mese.numero, _giorno!),
                righe: ordinaPerSpesa([
                  for (final r in dati.movimenti)
                    if (r.transazione.data.day == _giorno) r,
                ]),
              ),
          ],
        );
      },
    );
  }
}

/// Uscite dalla più grande a scendere (per importo assoluto), poi le
/// entrate, anch'esse dalla più grande.
List<RigaRegistro> ordinaPerSpesa(List<RigaRegistro> righe) {
  final ordinate = [...righe];
  ordinate.sort((a, b) {
    final ua = a.importo < 0, ub = b.importo < 0;
    if (ua != ub) return ua ? -1 : 1;
    return b.importo.abs().compareTo(a.importo.abs());
  });
  return ordinate;
}

class _Griglia extends StatelessWidget {
  const _Griglia({
    required this.calendario,
    required this.scelto,
    required this.onTap,
  });

  final CalendarioSpesa calendario;
  final int? scelto;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final mese = calendario.mese;
    // Caselle vuote prima del primo giorno: la settimana parte dal lunedì.
    final vuote = mese.inizio.weekday - 1;
    return LayoutBuilder(
      builder: (context, vincoli) {
        final stretto = vincoli.maxWidth < 500;
        final altezza = stretto ? 52.0 : 64.0;
        final caselle = <Widget>[
          for (final g in _giorniSettimana)
            Center(
              child: Text(
                g,
                style: stileIntestazione.copyWith(fontSize: stretto ? 11 : 12),
              ),
            ),
          for (var i = 0; i < vuote; i++) const SizedBox(),
          for (final g in calendario.giorni)
            _Casella(
              giorno: g,
              semaforo: calendario.semaforo(g),
              scelto: g.giorno == scelto,
              stretto: stretto,
              onTap: () => onTap(g.giorno),
              data: DateTime(mese.anno, mese.numero, g.giorno),
            ),
        ];
        final larghezza = (vincoli.maxWidth - 6 * 6) / 7;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, c) in caselle.indexed)
              SizedBox(
                width: larghezza,
                height: i < 7 ? 20 : altezza,
                child: c,
              ),
          ],
        );
      },
    );
  }
}

class _Casella extends StatelessWidget {
  const _Casella({
    required this.giorno,
    required this.semaforo,
    required this.scelto,
    required this.stretto,
    required this.onTap,
    required this.data,
  });

  final GiornoSpesa giorno;
  final Semaforo? semaforo;
  final bool scelto;
  final bool stretto;
  final VoidCallback onTap;
  final DateTime data;

  @override
  Widget build(BuildContext context) {
    final colori = semaforo == null ? null : coloriSemaforo(semaforo!);
    final testo = colori?.testo ?? Colori.testo;
    final spesa = giorno.variabile + giorno.fissa;
    final descrizione = [
      dataCompleta(data),
      if (giorno.variabile > 0)
        'spesa variabile ${formattaImporto(giorno.variabile, conValuta: true)}',
      if (giorno.fissa > 0)
        'spese fisse ${formattaImporto(giorno.fissa, conValuta: true)}',
      if (spesa == 0) 'nessuna spesa',
    ].join(', ');
    return Tooltip(
      message: descrizione,
      child: Semantics(
        label: descrizione,
        button: true,
        selected: scelto,
        excludeSemantics: true,
        child: Material(
          color: colori?.fondo ?? Colori.bianco,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: scelto ? Colori.accento : Colori.bordo,
              width: scelto ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(stretto ? 4 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${giorno.giorno}',
                    style: stile(
                      dimensione: stretto ? 12 : 13,
                      peso: 600,
                      colore: testo,
                    ),
                  ),
                  const Spacer(),
                  if (giorno.variabile > 0)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        stretto
                            ? formattaEuroInteri(giorno.variabile)
                            : '${formattaEuroInteri(giorno.variabile)} €',
                        style: stile(
                          dimensione: stretto ? 11 : 13,
                          peso: 600,
                          colore: testo,
                          cifre: true,
                        ),
                      ),
                    ),
                  // Le spese fisse si vedono come segno a parte, senza colore.
                  if (giorno.fissa > 0 && !stretto)
                    Text(
                      '+ ${formattaEuroInteri(giorno.fissa)} fisse',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: stile(
                        dimensione: 11,
                        colore: Colori.testoTenue,
                        cifre: true,
                      ),
                    )
                  else if (giorno.fissa > 0)
                    Text(
                      'F',
                      style: stile(dimensione: 10, colore: Colori.testoTenue),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TransazioniGiorno extends StatelessWidget {
  const _TransazioniGiorno({required this.data, required this.righe});

  final DateTime data;
  final List<RigaRegistro> righe;

  @override
  Widget build(BuildContext context) {
    return Riquadro(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(
              'Transazioni del ${dataCompleta(data)}',
              style: stile(peso: 600),
            ),
          ),
          if (righe.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'Nessuna transazione.',
                style: stile(colore: Colori.testoTenue),
              ),
            ),
          for (final r in righe)
            InkWell(
              key: Key('transazione-giorno-${r.transazione.id}'),
              // Il saldo iniziale si cambia da «Modifica conto».
              onTap: r.transazione.saldoIniziale
                  ? null
                  : () =>
                        apriNuovaTransazione(context, esistente: r.transazione),
              child: Container(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Colori.bordoLeggero)),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(testiRiga(r).beneficiario),
                          Text(
                            '${testiRiga(r).categoria} · ${r.conto}',
                            style: stile(
                              dimensione: 12,
                              colore: Colori.testoTenue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formattaImporto(r.importo, conValuta: true),
                      style: stile(
                        peso: 600,
                        cifre: true,
                        colore: r.importo < 0
                            ? Colori.testo
                            : Colori.accentoScuro,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
