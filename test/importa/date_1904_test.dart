// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:duckysaving/importa/foglio.dart';
import 'package:duckysaving/importa/tabella.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _xlsx(String proprieta) {
  final a = Archive();
  a.addFile(
    ArchiveFile.string(
      'xl/workbook.xml',
      '<workbook>$proprieta<sheets><sheet name="A"/></sheets></workbook>',
    ),
  );
  a.addFile(
    ArchiveFile.string(
      'xl/worksheets/sheet1.xml',
      '<worksheet><sheetData><row><c><v>44867</v></c><c><v>12.5</v></c></row>'
          '</sheetData></worksheet>',
    ),
  );
  return Uint8List.fromList(ZipEncoder().encodeBytes(a));
}

void main() {
  for (final (nome, proprieta, data) in [
    ('1', '<workbookPr date1904="1"/>', DateTime(2026, 11, 3)),
    ('true', '<workbookPr date1904="true"/>', DateTime(2026, 11, 3)),
    ('assente', '', DateTime(2022, 11, 2)),
  ]) {
    test('calendario 1904: $nome', () {
      final f = leggiXlsx(_xlsx(proprieta)).single;
      expect(dataCella(f.cella(0, 0), OrdineData.giornoMese), data);
      expect(importoCella(f.cella(0, 1)), 1250);
    });
  }
}
