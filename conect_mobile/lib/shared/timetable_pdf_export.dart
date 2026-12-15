import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class TimetablePdfEntry {
  const TimetablePdfEntry({
    required this.dayOfWeek,
    required this.period,
    required this.startTime,
    required this.endTime,
    required this.subject,
    this.details = '',
  });

  final int dayOfWeek;
  final int period;
  final String startTime;
  final String endTime;
  final String subject;
  final String details;
}

Future<void> exportTimetablePdf({
  required String name,
  required String className,
  required List<TimetablePdfEntry> entries,
  required String fileName,
}) async {
  final sortedEntries = [...entries]..sort((a, b) {
      final startCompare =
          _timeInMinutes(a.startTime).compareTo(_timeInMinutes(b.startTime));
      return startCompare == 0 ? a.period.compareTo(b.period) : startCompare;
    });

  final slots = <String>[];
  for (final entry in sortedEntries) {
    final key = _slotKey(entry);
    if (!slots.contains(key)) slots.add(key);
  }

  final document = pw.Document();
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(30, 24, 30, 28),
      build: (_) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.Text(
                'CLASS SCHEDULE',
                style: pw.TextStyle(
                  font: pw.Font.timesItalic(),
                  fontSize: 39,
                  color: PdfColors.grey800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            pw.SizedBox(width: 24),
            _labelLine('NAME', name, 150),
            pw.SizedBox(width: 16),
            _labelLine('CLASS', className, 150),
          ],
        ),
        pw.SizedBox(height: 24),
        pw.Table(
          columnWidths: const {
            0: pw.FixedColumnWidth(82),
            1: pw.FlexColumnWidth(1),
            2: pw.FlexColumnWidth(1),
            3: pw.FlexColumnWidth(1),
            4: pw.FlexColumnWidth(1),
            5: pw.FlexColumnWidth(1),
            6: pw.FixedColumnWidth(112),
          },
          border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.65),
          children: [
            pw.TableRow(
              children: [
                for (final label in const [
                  'TIME',
                  'MON',
                  'TUE',
                  'WED',
                  'THU',
                  'FRI',
                  'NOTE',
                ])
                  _headerCell(label),
              ],
            ),
            for (var slotIndex = 0; slotIndex < slots.length; slotIndex++)
              pw.TableRow(
                children: [
                  _timeCell(slots[slotIndex], slotIndex),
                  for (var day = 1; day <= 5; day++)
                    _scheduleCell(
                      sortedEntries
                          .where((entry) =>
                              entry.dayOfWeek == day &&
                              _slotKey(entry) == slots[slotIndex])
                          .toList(),
                      slotIndex,
                    ),
                  _noteCell(
                      sortedEntries.where((entry) {
                        return entry.dayOfWeek >= 6 &&
                            _slotKey(entry) == slots[slotIndex];
                      }).toList(),
                      slotIndex),
                ],
              ),
          ],
        ),
      ],
    ),
  );

  await Printing.layoutPdf(
    name: fileName,
    onLayout: (_) async => document.save(),
  );
}

pw.Widget _labelLine(String label, String value, double width) {
  return pw.SizedBox(
    width: width,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '$label  ${_pdfText(value).toUpperCase()}',
          maxLines: 1,
          overflow: pw.TextOverflow.clip,
          style: pw.TextStyle(
            font: pw.Font.times(),
            fontSize: 10,
            color: PdfColors.grey800,
            letterSpacing: 1.1,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Container(height: 0.7, color: PdfColors.grey700),
      ],
    ),
  );
}

pw.Widget _headerCell(String label) => pw.Container(
      height: 31,
      alignment: pw.Alignment.center,
      color: PdfColors.grey300,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      child: pw.Text(
        label,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          font: pw.Font.times(),
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.grey800,
          letterSpacing: 1,
        ),
      ),
    );

pw.Widget _timeCell(String slot, int index) => pw.Container(
      height: 38,
      alignment: pw.Alignment.center,
      color: index.isEven ? PdfColors.grey100 : PdfColors.white,
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        slot,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          font: pw.Font.times(),
          fontSize: 9,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.grey800,
        ),
      ),
    );

pw.Widget _scheduleCell(List<TimetablePdfEntry> entries, int index) =>
    pw.Container(
      constraints: const pw.BoxConstraints(minHeight: 38),
      color: index.isEven ? PdfColors.white : PdfColors.grey50,
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          for (final entry in entries) ...[
            if (entries.indexOf(entry) > 0) pw.SizedBox(height: 3),
            pw.Text(
              _pdfText(entry.subject).isEmpty ? '-' : _pdfText(entry.subject),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: pw.Font.times(),
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey800,
              ),
            ),
            if (_pdfText(entry.details).isNotEmpty)
              pw.Text(
                _pdfText(entry.details),
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                  fontSize: 7,
                  color: PdfColors.grey700,
                ),
              ),
          ],
        ],
      ),
    );

pw.Widget _noteCell(List<TimetablePdfEntry> entries, int index) => pw.Container(
      constraints: const pw.BoxConstraints(minHeight: 38),
      color: index.isEven ? PdfColors.white : PdfColors.grey50,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          for (final entry in entries)
            pw.Text(
              [
                '${entry.dayOfWeek == 6 ? 'SAT' : 'SUN'}: ${_pdfText(entry.subject).isEmpty ? '-' : _pdfText(entry.subject)}',
                if (_pdfText(entry.details).isNotEmpty) _pdfText(entry.details),
              ].join('\n'),
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800),
            ),
        ],
      ),
    );

String _slotKey(TimetablePdfEntry entry) {
  final start = _pdfText(entry.startTime).trim();
  final end = _pdfText(entry.endTime).trim();
  if (start.isNotEmpty) return end.isEmpty ? start : '$start - $end';
  return 'PERIOD ${entry.period}';
}

int _timeInMinutes(String value) {
  final match = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
      .firstMatch(value.trim());
  if (match == null) return 24 * 60;
  var hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  final meridiem = match.group(3)?.toUpperCase();
  if (meridiem == 'PM' && hour < 12) hour += 12;
  if (meridiem == 'AM' && hour == 12) hour = 0;
  return hour * 60 + minute;
}

String _pdfText(String value) => value
    .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
