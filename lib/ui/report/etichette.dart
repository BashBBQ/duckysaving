// SPDX-License-Identifier: GPL-3.0-or-later
/// Etichette tradotte degli elenchi del Report.
library;

import '../../core/report.dart';
import '../../l10n/app_localizations.dart';

extension EtichettaPeriodoReport on PeriodoReport {
  String etichetta(AppLocalizations l) => switch (this) {
    PeriodoReport.mese => l.rpPeriodoMese,
    PeriodoReport.treMesi => l.rpPeriodoTreMesi,
    PeriodoReport.seiMesi => l.rpPeriodoSeiMesi,
    PeriodoReport.anno => l.rpPeriodoAnno,
    PeriodoReport.dodiciMesi => l.rpPeriodoDodiciMesi,
    PeriodoReport.aScelta => l.rpPeriodoAScelta,
  };
}

extension EtichettaMisuraReport on MisuraReport {
  String etichetta(AppLocalizations l) => switch (this) {
    MisuraReport.assegnato => l.colAssegnato,
    MisuraReport.speso => l.colSpeso,
  };
}
