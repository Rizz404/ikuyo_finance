// ignore_for_file: depend_on_referenced_packages
// * archive dan xml ikut lewat excel_community; hanya untuk membaca XML mentah
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Sel seperti tertulis di file, tanpa tafsiran paket Excel
class RawCell {
  /// Atribut `t`: `s` teks bersama, null angka
  final String? type;

  /// Isi `<v>`; untuk teks sudah diambil dari sharedStrings
  final String value;

  /// Kode format angka dari styles.xml
  final String format;

  final bool hasFormula;

  const RawCell(this.type, this.value, this.format, this.hasFormula);

  bool get isNumber => type == null;

  bool get isText => type == 's';

  @override
  String toString() => '${type ?? 'n'}|$value|$format';
}

class RawSheet {
  /// Kunci: alamat sel seperti `H2`
  final Map<String, RawCell> cells;

  /// Lebar kolom menurut huruf
  final Map<String, double> widths;

  const RawSheet(this.cells, this.widths);

  RawCell operator [](String ref) => cells[ref]!;
}

const _builtInFormats = {0: 'General', 3: '#,##0', 4: '#,##0.00'};

Map<String, RawSheet> readRawXlsx(String path) {
  final archive = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
  XmlDocument xml(String name) => XmlDocument.parse(
    utf8.decode(archive.findFile(name)!.content as List<int>),
  );

  final strings = [
    for (final si in xml('xl/sharedStrings.xml').findAllElements('si'))
      si.findAllElements('t').map((t) => t.innerText).join(),
  ];

  final styles = xml('xl/styles.xml');
  final formats = {
    ..._builtInFormats,
    for (final f in styles.findAllElements('numFmt'))
      int.parse(f.getAttribute('numFmtId')!): f.getAttribute('formatCode')!,
  };
  final styleFormats = [
    for (final xf
        in styles.findAllElements('cellXfs').first.findElements('xf'))
      int.parse(xf.getAttribute('numFmtId') ?? '0'),
  ];

  final targets = {
    for (final r in xml(
      'xl/_rels/workbook.xml.rels',
    ).findAllElements('Relationship'))
      r.getAttribute('Id'): r.getAttribute('Target')!,
  };

  return {
    for (final sheet in xml('xl/workbook.xml').findAllElements('sheet'))
      sheet.getAttribute('name')!: _sheet(
        xml('xl/${targets[sheet.getAttribute('r:id')]}'),
        strings,
        [for (final id in styleFormats) formats[id] ?? 'builtin $id'],
      ),
  };
}

RawSheet _sheet(
  XmlDocument document,
  List<String> strings,
  List<String> styleFormats,
) {
  final cells = <String, RawCell>{};
  for (final c in document.findAllElements('c')) {
    final type = c.getAttribute('t');
    final raw = c.findElements('v').firstOrNull?.innerText ?? '';
    cells[c.getAttribute('r')!] = RawCell(
      type,
      type == 's' ? strings[int.parse(raw)] : raw,
      styleFormats[int.parse(c.getAttribute('s') ?? '0')],
      c.findElements('f').isNotEmpty,
    );
  }
  return RawSheet(cells, {
    for (final col in document.findAllElements('col'))
      String.fromCharCode(64 + int.parse(col.getAttribute('min')!)):
          double.parse(col.getAttribute('width')!),
  });
}
