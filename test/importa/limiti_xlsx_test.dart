import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:duckysaving/importa/tabella.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _zip(Map<String, String> voci) {
  final a = Archive();
  voci.forEach((n, t) => a.addFile(ArchiveFile.string(n, t)));
  return Uint8List.fromList(ZipEncoder().encodeBytes(a));
}

const _libro = '<workbook><sheets><sheet name="A"/></sheets></workbook>';
const _foglio =
    '<worksheet><sheetData><row><c><v>1</v></c></row></sheetData></worksheet>';

Matcher _errore(String testo) => throwsA(
  isA<FoglioNonValido>().having((e) => e.messaggio, 'm', contains(testo)),
);

void main() {
  final buono = _zip({
    'xl/workbook.xml': _libro,
    'xl/worksheets/sheet1.xml': _foglio,
  });

  test('entro i limiti si legge', () {
    expect(leggiXlsx(buono).single.cella(0, 0).testo, '1');
  });

  test('file troppo grande', () {
    expect(
      () => leggiXlsx(buono, limiti: const LimitiXlsx(byteFile: 10)),
      _errore('troppo grande'),
    );
  });

  test('troppe voci', () {
    expect(
      () => leggiXlsx(buono, limiti: const LimitiXlsx(voci: 1)),
      _errore('troppe voci'),
    );
  });

  test('troppi dati decompressi', () {
    final bomba = _zip({'xl/workbook.xml': _libro, 'x': ' ' * 100000});
    expect(
      () => leggiXlsx(bomba, limiti: const LimitiXlsx(byteDecompressi: 5000)),
      _errore('troppi dati'),
    );
  });

  test('più schede sulla stessa voce contano ogni volta', () {
    final libro =
        '<workbook><sheets>${'<sheet name="A" r:id="x" xmlns:r="r"/>' * 50}'
        '</sheets></workbook>';
    final byte = _zip({
      'xl/workbook.xml': libro,
      'xl/_rels/workbook.xml.rels': '<Relationships><Relationship Id="x" Target="s.xml"/></Relationships>',
      'xl/s.xml': _foglio,
    });
    expect(
      () => leggiXlsx(byte, limiti: const LimitiXlsx(byteDecompressi: 4000)),
      _errore('troppi dati'),
    );
  });

  test('voce più grande di quanto dichiara', () {
    final byte = _zip({
      'xl/workbook.xml': _libro,
      'xl/worksheets/sheet1.xml': '$_foglio${' ' * 100000}',
    });
    // Si abbassa la dimensione dichiarata nell'indice dell'ultima voce.
    final indice = latin1.decode(byte).lastIndexOf('PK\x01\x02');
    ByteData.sublistView(byte).setUint32(indice + 24, 10, Endian.little);
    expect(() => leggiXlsx(byte), _errore('non è un .xlsx valido'));
  });
}
