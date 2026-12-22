import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'db.dart';
import 'logic.dart';

/// PDFs for receipts, ID cards, result cards, admission forms, reports.
/// Printing uses the Android system print service (Wi-Fi printers and
/// Bluetooth printers registered with Android). Direct Bluetooth thermal
/// ESC/POS printing is not built in; see LIMITATIONS.md.
class PdfService {
  static pw.Widget _header(Map<String, String> s, String title) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          s['academy_name'] ?? 'Academy',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          textAlign: pw.TextAlign.center,
        ),
        if ((s['academy_address'] ?? '').isNotEmpty)
          pw.Text(
            s['academy_address']!,
            style: const pw.TextStyle(fontSize: 9),
          ),
        if ((s['academy_phone'] ?? '').isNotEmpty)
          pw.Text(
            'Phone: ${s['academy_phone']}',
            style: const pw.TextStyle(fontSize: 9),
          ),
        pw.SizedBox(height: 6),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromInt(0xFF0B2A5B),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Text(
            title,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.SizedBox(height: 10),
      ],
    );
  }

  static pw.Widget _footer(Map<String, String> s) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14),
    child: pw.Text(
      '${s['powered_by'] ?? 'Powered by HAMQORIX'}  •  HAMQORIX Software House — Turning Ideas Into Software.',
      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
      textAlign: pw.TextAlign.center,
    ),
  );

  static pw.Widget _kv(String k, String v) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          k,
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
        ),
        pw.Text(v, style: const pw.TextStyle(fontSize: 10)),
      ],
    ),
  );

  static Future<Uint8List> receipt({
    required Map<String, String> settings,
    required DbRow payment,
    required DbRow invoice,
    required double balanceAfter,
  }) async {
    final doc = pw.Document();
    final cur = settings['currency'] ?? 'PKR';
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _header(settings, 'FEE RECEIPT'),
            _kv('Receipt No', payment['receipt_no'].toString()),
            _kv('Date', payment['paid_date'].toString()),
            _kv('Student', invoice['student_name']?.toString() ?? ''),
            _kv('Registration', invoice['reg_no']?.toString() ?? ''),
            _kv('For', invoice['title'].toString()),
            _kv('Invoice Amount', money(invoice['amount'] as num, cur)),
            if (((invoice['discount'] as num?) ?? 0) > 0)
              _kv('Discount', money(invoice['discount'] as num, cur)),
            if (((invoice['scholarship'] as num?) ?? 0) > 0)
              _kv('Scholarship', money(invoice['scholarship'] as num, cur)),
            if (((invoice['late_fee'] as num?) ?? 0) > 0)
              _kv('Late Fee', money(invoice['late_fee'] as num, cur)),
            pw.Divider(),
            _kv('Amount Paid', money(payment['amount'] as num, cur)),
            _kv('Payment Method', payment['method'].toString()),
            _kv('Balance Remaining', money(balanceAfter, cur)),
            if ((payment['received_by'] ?? '').toString().isNotEmpty)
              _kv('Received By', payment['received_by'].toString()),
            pw.SizedBox(height: 24),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Student Signature',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Academy Signature',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
            _footer(settings),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> idCard({
    required Map<String, String> settings,
    required DbRow student,
    String courseName = '',
    String batchName = '',
  }) async {
    final doc = pw.Document();
    final name = student['name'].toString();
    final initials = name
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(
          85.6 * PdfPageFormat.mm,
          54 * PdfPageFormat.mm,
        ),
        margin: const pw.EdgeInsets.all(10),
        build: (ctx) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: PdfColor.fromInt(0xFF0B2A5B),
              width: 1.5,
            ),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          padding: const pw.EdgeInsets.all(8),
          child: pw.Column(
            children: [
              pw.Text(
                settings['academy_short'] ??
                    settings['academy_name'] ??
                    'Academy',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.Text(
                'STUDENT ID CARD',
                style: pw.TextStyle(
                  fontSize: 8,
                  color: PdfColor.fromInt(0xFF0097B7),
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Row(
                children: [
                  pw.Container(
                    width: 52,
                    height: 62,
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFF0B2A5B),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      initials,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          name,
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          'Reg: ${student['reg_no'] ?? ''}',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                        if (courseName.isNotEmpty)
                          pw.Text(
                            'Course: $courseName',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                        if (batchName.isNotEmpty)
                          pw.Text(
                            'Batch: $batchName',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                        pw.Text(
                          'Phone: ${student['phone'] ?? ''}',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                        pw.Text(
                          'Session: ${settings['academic_session'] ?? ''}',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.Spacer(),
              pw.Text(
                settings['powered_by'] ?? 'Powered by HAMQORIX',
                style: const pw.TextStyle(
                  fontSize: 7,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> resultCard({
    required Map<String, String> settings,
    required String examName,
    required DbRow student,
    required List<DbRow> results,
  }) async {
    final doc = pw.Document();
    var obt = 0.0, tot = 0.0;
    for (final r in results) {
      obt += (r['obtained'] as num).toDouble();
      tot += (r['total_marks'] as num).toDouble();
    }
    final pct = percentage(obtained: obt, total: tot);
    doc.addPage(
      pw.Page(
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _header(settings, 'RESULT CARD'),
            _kv('Exam', examName),
            _kv('Student', student['name'].toString()),
            _kv('Registration', student['reg_no']?.toString() ?? ''),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: [
                'Subject',
                'Obtained',
                'Total',
                'Percent',
                'Grade',
                'Result',
              ],
              data: results
                  .map(
                    (r) => [
                      r['subject'].toString(),
                      (r['obtained'] as num).toStringAsFixed(0),
                      (r['total_marks'] as num).toStringAsFixed(0),
                      '${r['percent']}%',
                      r['grade'].toString(),
                      (r['pass'] == true) ? 'Pass' : 'Fail',
                    ],
                  )
                  .toList(),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF0B2A5B),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 10),
            _kv(
              'Total',
              '${obt.toStringAsFixed(0)} / ${tot.toStringAsFixed(0)}',
            ),
            _kv('Percentage', '$pct%'),
            _kv('Overall Grade', gradeFor(pct)),
            _footer(settings),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> admissionForm({
    required Map<String, String> settings,
    required DbRow admission,
    String courseName = '',
    String batchName = '',
  }) async {
    final doc = pw.Document();
    final cur = settings['currency'] ?? 'PKR';
    doc.addPage(
      pw.Page(
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _header(settings, 'ADMISSION FORM'),
            _kv('Applicant', admission['applicant_name'].toString()),
            _kv('Phone', admission['phone']?.toString() ?? ''),
            _kv('Guardian', admission['guardian_name']?.toString() ?? ''),
            _kv('Course', courseName),
            _kv('Batch', batchName),
            _kv(
              'Admission Fee',
              money((admission['admission_fee'] as num?) ?? 0, cur),
            ),
            _kv(
              'Documents Verified',
              admission['documents_verified']?.toString() ?? 'No',
            ),
            _kv('Status', admission['status']?.toString() ?? ''),
            _kv('Applied Date', admission['applied_date']?.toString() ?? ''),
            pw.SizedBox(height: 30),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Applicant Signature',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Academy Signature',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
            _footer(settings),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> report({
    required Map<String, String> settings,
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
  }) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (ctx) => [
          _header(settings, title.toUpperCase()),
          pw.Text(
            'Generated: ${todayStr()}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 8),
          if (rows.isEmpty)
            pw.Text('No records found.')
          else
            pw.TableHelper.fromTextArray(
              headers: headers,
              data: rows,
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 8,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF0B2A5B),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
            ),
          _footer(settings),
        ],
      ),
    );
    return doc.save();
  }

  static Future<void> printPdf(Uint8List bytes, String name) =>
      Printing.layoutPdf(onLayout: (_) async => bytes, name: name);

  static Future<void> sharePdf(Uint8List bytes, String filename) =>
      Printing.sharePdf(bytes: bytes, filename: filename);
}
