/// A small CSV reader (RFC 4180), enough for the directory files: commas,
/// double-quoted fields with commas, quotes ("") and line breaks inside, and
/// LF or CRLF line ends. Throws [FormatException] on a stray quote.
library;

List<List<String>> parseCsv(String text) {
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  final records = <List<String>>[];
  var record = <String>[];
  final field = StringBuffer();
  var quoted = false;
  var line = 1;

  void endField() {
    record.add(field.toString());
    field.clear();
  }

  void endRecord() {
    endField();
    // A blank line is no record.
    if (!(record.length == 1 && record.single.isEmpty)) records.add(record);
    record = <String>[];
  }

  var i = 0;
  while (i < text.length) {
    final c = text[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i += 2;
          continue;
        }
        quoted = false;
        i++;
        if (i < text.length && !',\r\n'.contains(text[i])) {
          throw FormatException('line $line: text after a closing quote');
        }
        continue;
      }
      if (c == '\n') line++;
      field.write(c);
      i++;
      continue;
    }
    switch (c) {
      case '"' when field.isEmpty:
        quoted = true;
      case '"':
        throw FormatException('line $line: a quote inside an unquoted field');
      case ',':
        endField();
      case '\r' when i + 1 < text.length && text[i + 1] == '\n':
        break; // the \n ends the record
      case '\n' || '\r':
        endRecord();
        line++;
      default:
        field.write(c);
    }
    i++;
  }
  if (quoted) throw FormatException('line $line: a quoted field never ends');
  if (field.isNotEmpty || record.isNotEmpty) endRecord();
  return records;
}
