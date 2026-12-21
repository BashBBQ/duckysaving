// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/ui/sincronizzazione/schermata_sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('La cartella scelta diventa un percorso senza barra finale', () {
    expect(
      percorsoScelto(
        Uri.directory('/home/a/Dropbox/Città nostra', windows: false),
        windows: false,
      ),
      '/home/a/Dropbox/Città nostra',
    );
    expect(
      percorsoScelto(
        Uri.directory(r'C:\Users\a\Dropbox', windows: true),
        windows: true,
      ),
      r'C:\Users\a\Dropbox',
    );
  });

  test('La radice resta com\'è', () {
    expect(percorsoScelto(Uri.directory('/'), windows: false), '/');
    expect(
      percorsoScelto(Uri.directory(r'D:\', windows: true), windows: true),
      r'D:\',
    );
  });
}
