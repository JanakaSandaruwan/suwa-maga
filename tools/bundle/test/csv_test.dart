import 'package:flutter_test/flutter_test.dart';
import 'package:suwa_maga_bundle/bundle.dart';

void main() {
  group('parseCsv', () {
    test('reads plain fields and LF or CRLF line ends', () {
      expect(parseCsv('a,b\n1,2\r\n3,4\n'), [
        ['a', 'b'],
        ['1', '2'],
        ['3', '4'],
      ]);
    });

    test('reads quoted fields with commas, quotes and line breaks', () {
      expect(parseCsv('a,b\n"x, y","say ""hi""\nthen go"\n'), [
        ['a', 'b'],
        ['x, y', 'say "hi"\nthen go'],
      ]);
    });

    test('keeps empty fields and skips blank lines', () {
      expect(parseCsv('a,b,c\n1,,3\n\n,,\n'), [
        ['a', 'b', 'c'],
        ['1', '', '3'],
        ['', '', ''],
      ]);
    });

    test('drops a byte order mark and reads a last line with no line end', () {
      expect(parseCsv('\uFEFFa,b\n1,2'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });

    test('fails on a stray quote', () {
      expect(() => parseCsv('a,b\n1,x"y\n'), throwsFormatException);
      expect(() => parseCsv('a,b\n"1"x,2\n'), throwsFormatException);
      expect(() => parseCsv('a,b\n"1,2\n'), throwsFormatException);
    });
  });
}
