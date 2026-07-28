import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/models/models.dart';
import '../../core/utils/date_format.dart';

/// Compiles pet + clinical data into a formatted PDF and opens the share sheet
/// (spec 5.9 / 7.3). Generated on-demand; nothing is stored server-side.
Future<void> sharePetHealthPdf({
  required Pet pet,
  required List<Vaccination> vaccinations,
  required List<Deworming> dewormings,
  required List<Medication> medications,
  required List<Visit> visits,
}) async {
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (ctx) => [
        pw.Header(level: 0, text: '${pet.name} — Health Record'),
        pw.Text('Species: ${pet.species}    Breed: ${_v(pet.breed)}'),
        pw.Text(
            'Sex: ${_v(pet.sex)}    DOB: ${fmtDate(pet.dob)}    Age: ${pet.ageLabel}'),
        if ((pet.microchipNumber ?? '').isNotEmpty)
          pw.Text('Microchip: ${pet.microchipNumber}'),
        if ((pet.rabiesTagNumber ?? '').isNotEmpty)
          pw.Text('Rabies tag: ${pet.rabiesTagNumber}'),
        _table('Vaccinations', ['Vaccine', 'Given', 'Next due'],
            [for (final v in vaccinations) [v.vaccineType, fmtDate(v.dateGiven), fmtDate(v.nextDueDate)]]),
        _table('Deworming', ['Given', 'Next due'],
            [for (final d in dewormings) [fmtDate(d.dateGiven), fmtDate(d.nextDueDate)]]),
        _table('Medications', ['Drug', 'Dose', 'Frequency', 'Start', 'End', 'Active'],
            [for (final m in medications) [m.drugName, _v(m.dose), m.frequency, fmtDate(m.startDate), fmtDate(m.endDate), m.active ? 'Yes' : 'No']]),
        _table('Visit Log', ['Date', 'Complaint', 'Diagnosis', 'Treatment'],
            [for (final v in visits) [fmtDate(v.date), _v(v.complaint), _v(v.diagnosis), _v(v.treatment)]]),
        _weight('Weight Trend', pet.weightLog),
        pw.SizedBox(height: 18),
        pw.Text(
          'This is a pet health record, not an official government-issued certificate.',
          style: pw.TextStyle(
              fontSize: 8, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700),
        ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: '${_safe(pet.name)}_health_record.pdf',
  );
}

pw.Widget _table(String title, List<String> headers, List<List<String>> rows) {
  return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.SizedBox(height: 14),
    pw.Text(title,
        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
    pw.SizedBox(height: 6),
    if (rows.isEmpty)
      pw.Text('None recorded.', style: const pw.TextStyle(fontSize: 9))
    else
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerStyle:
            pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellAlignment: pw.Alignment.centerLeft,
      ),
  ]);
}

pw.Widget _weight(String title, List<WeightEntry> log) {
  final sorted = [...log]..sort(
      (a, b) => (a.date ?? DateTime(1900)).compareTo(b.date ?? DateTime(1900)));
  return _table(title, ['Date', 'Weight (kg)'],
      [for (final w in sorted) [fmtDate(w.date), w.weightKg.toStringAsFixed(1)]]);
}

String _v(String s) => s.trim().isEmpty ? '—' : s.trim();
String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
