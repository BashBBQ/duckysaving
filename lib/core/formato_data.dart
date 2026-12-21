// SPDX-License-Identifier: GPL-3.0-or-later
/// Date per l'interfaccia nella lingua corrente: in italiano «14/11/2026» e
/// «14/11», in inglese «11/14/2026» e «11/14» (mese e giorno come nel
/// formato standard inglese).
library;

import 'lingua.dart';

String dueCifre(int n) => n.toString().padLeft(2, '0');

/// «14/11» o «11/14»
String dataBreve(DateTime d) => Lingua.inglese
    ? '${dueCifre(d.month)}/${dueCifre(d.day)}'
    : '${dueCifre(d.day)}/${dueCifre(d.month)}';

/// «14/11/2026» o «11/14/2026»
String dataCompleta(DateTime d) => '${dataBreve(d)}/${d.year}';
