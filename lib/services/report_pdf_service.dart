import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'transaction_service.dart';

class ReportExportResult {
  const ReportExportResult({
    required this.filePath,
    required this.fileName,
    required this.bytes,
  });

  final String filePath;
  final String fileName;
  final Uint8List bytes;
}

class ReportPdfService {
  ReportPdfService._();

  static final ReportPdfService instance = ReportPdfService._();

  Future<ReportExportResult> exportMonthlyReport({
    required String periodLabel,
    required List<TransactionEntry> transactions,
    required double monthlyIncome,
  }) async {
    final now = DateTime.now();
    final expenseEntries = transactions
        .where((entry) => entry.amount < 0)
        .toList();
    final incomeEntries = transactions
        .where((entry) => entry.amount > 0)
        .toList();

    final totalExpenses = expenseEntries.fold<double>(
      0.0,
      (sum, entry) => sum + entry.amount.abs(),
    );
    final totalIncome = incomeEntries.fold<double>(
      0.0,
      (sum, entry) => sum + entry.amount,
    );
    final netBalance = totalIncome - totalExpenses;
    final budgetUsage = monthlyIncome > 0
        ? (totalExpenses / monthlyIncome) * 100
        : 0.0;

    final categoryTotals = <String, double>{};
    for (final entry in expenseEntries) {
      categoryTotals.update(
        entry.category,
        (value) => value + entry.amount.abs(),
        ifAbsent: () => entry.amount.abs(),
      );
    }

    final topCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final pdf = pw.Document(theme: await _buildPdfTheme());

    pdf.addPage(
      pw.MultiPage(
        pageTheme: const pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(28),
        ),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: PdfColors.indigo900,
              borderRadius: pw.BorderRadius.circular(18),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'FinWise Monthly Report',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Period: $periodLabel',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 12,
                  ),
                ),
                pw.Text(
                  'Generated: ${_formatDateTime(now)}',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          pw.Row(
            children: [
              _summaryTile('Income', totalIncome),
              pw.SizedBox(width: 12),
              _summaryTile('Expenses', totalExpenses),
              pw.SizedBox(width: 12),
              _summaryTile('Balance', netBalance),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColors.teal50,
              borderRadius: pw.BorderRadius.circular(16),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Budget Snapshot',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blueGrey900,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Configured monthly income: Rs ${_amount(monthlyIncome)}',
                ),
                pw.Text('Budget usage: ${budgetUsage.toStringAsFixed(1)}%'),
                pw.Text('Transactions included: ${transactions.length}'),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Top Spending Categories',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey900,
            ),
          ),
          pw.SizedBox(height: 10),
          if (topCategories.isEmpty)
            pw.Text('No expense data available for this period.')
          else
            pw.TableHelper.fromTextArray(
              headers: const ['Category', 'Amount (Rs)'],
              data: topCategories
                  .take(8)
                  .map((entry) => [entry.key, _amount(entry.value)])
                  .toList(),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.indigo700,
              ),
              cellHeight: 30,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
              },
            ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Recent Transactions',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey900,
            ),
          ),
          pw.SizedBox(height: 10),
          if (transactions.isEmpty)
            pw.Text('No transactions available.')
          else
            pw.TableHelper.fromTextArray(
              headers: const ['Date', 'Title', 'Category', 'Amount (Rs)'],
              data: transactions
                  .take(12)
                  .map(
                    (entry) => [
                      _formatDate(entry.dateTime),
                      entry.title,
                      entry.category,
                      entry.amount.toStringAsFixed(2),
                    ],
                  )
                  .toList(),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.teal700,
              ),
              cellHeight: 28,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
              },
            ),
        ],
      ),
    );

    final fileName =
        'finwise-monthly-report-${now.year}-${now.month.toString().padLeft(2, '0')}.pdf';
    final bytes = await pdf.save();
    final outputDir = await getTemporaryDirectory();
    final file = File('${outputDir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    return ReportExportResult(
      filePath: file.path,
      fileName: fileName,
      bytes: bytes,
    );
  }

  Future<pw.ThemeData> _buildPdfTheme() async {
    final baseFont = await _loadUnicodeFont(
      regularCandidates: const [
        '/system/fonts/Roboto-Regular.ttf',
        '/system/fonts/NotoSans-Regular.ttf',
      ],
      bundledAssetPath: 'assets/fonts/NotoSans-Regular.ttf',
    );
    final boldFont = await _loadUnicodeFont(
      regularCandidates: const [
        '/system/fonts/Roboto-Bold.ttf',
        '/system/fonts/NotoSans-Bold.ttf',
      ],
      bundledAssetPath: 'assets/fonts/NotoSans-Bold.ttf',
    );

    if (baseFont != null && boldFont != null) {
      return pw.ThemeData.withFont(base: baseFont, bold: boldFont);
    }
    if (baseFont != null) {
      return pw.ThemeData.withFont(base: baseFont, bold: baseFont);
    }
    return pw.ThemeData.base();
  }

  Future<pw.Font?> _loadUnicodeFont({
    required List<String> regularCandidates,
    required String bundledAssetPath,
  }) async {
    for (final path in regularCandidates) {
      final file = File(path);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        return pw.Font.ttf(bytes.buffer.asByteData());
      }
    }

    try {
      final assetData = await rootBundle.load(bundledAssetPath);
      return pw.Font.ttf(assetData);
    } catch (_) {
      return null;
    }
  }

  pw.Widget _summaryTile(String label, double amount) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          borderRadius: pw.BorderRadius.circular(14),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(color: PdfColors.blueGrey700, fontSize: 11),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Rs ${_amount(amount)}',
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _amount(double value) => value.toStringAsFixed(2);

  static String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  static String _formatDateTime(DateTime value) {
    final date = _formatDate(value);
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$date $hour:$minute';
  }
}
