import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf_lib;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../data/database/database_helper.dart';

class ReportService {
  final DatabaseHelper _db = DatabaseHelper();
  final pw.Font _baseFont = pw.Font.helvetica();

  static const String businessName = 'Ndunyu Motorbikes Spares Shop';
  static const String location = 'Kianyaga';

  String _sanitizeFileName(String title) {
    final sanitized = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return sanitized.replaceAll(RegExp(r'\s+'), '_');
  }

  int _normalizeStart(DateTime date) {
    return DateTime(date.year, date.month, date.day).millisecondsSinceEpoch;
  }

  int _normalizeEnd(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59, 999).millisecondsSinceEpoch;
  }

  bool _isWithinRange(int timestamp, DateTime? startDate, DateTime? endDate) {
    if (startDate == null || endDate == null) return true;
    final startMs = _normalizeStart(startDate);
    final endMs = _normalizeEnd(endDate);
    return timestamp >= startMs && timestamp <= endMs;
  }

  Future<void> generateDetailedSalesReport({
    DateTime? startDate,
    DateTime? endDate,
    required String title,
  }) async {
    final sales = await _db.query('sales');
    final users = await _db.query('users');
    final inventory = await _db.getInventory();

    final cashierNames = <String, String>{};
    for (var user in users) {
      if (user['id'] != null && user['username'] != null) {
        cashierNames[user['id'] as String] = user['username'] as String;
      }
    }

    final itemNames = <String, String>{};
    for (var item in inventory) {
      if (item['id'] != null && item['name'] != null) {
        itemNames[item['id'] as String] = item['name'] as String;
      }
    }

    final filteredSales = sales.where((sale) {
      final saleTimestamp = sale['sale_date'] as int?;
      if (saleTimestamp == null) return false;
      return _isWithinRange(saleTimestamp, startDate, endDate);
    }).toList();

    filteredSales.sort((a, b) => (b['sale_date'] as int).compareTo(a['sale_date'] as int));

    final rows = <List<String>>[];
    double totalSales = 0;
    double totalProfit = 0;
    double totalCommissionPaid = 0;
    double totalCash = 0;
    double totalMpesa = 0;

    for (var sale in filteredSales) {
      final saleItems = await _db.query('sale_items', where: 'sale_id = ?', whereArgs: [sale['id']]);
      final saleDate = DateTime.fromMillisecondsSinceEpoch(sale['sale_date'] as int).toLocal();
      final saleDateLabel = DateFormat.yMMMd().format(saleDate);
      final cashierName = cashierNames[sale['cashier_id']] ?? 'Unknown';
      final paymentMethod = sale['payment_method']?.toString() ?? 'Unknown';
      final mpesaCode = sale['mpesa_code']?.toString() ?? '';
      final cashAmount = (sale['cash_amount'] as num?)?.toDouble() ?? 0.0;
      final mpesaAmount = (sale['mpesa_amount'] as num?)?.toDouble() ?? 0.0;

      totalSales += (sale['total_amount'] as num?)?.toDouble() ?? 0.0;
      totalCash += cashAmount;
      totalMpesa += mpesaAmount;

      for (var item in saleItems) {
        final quantity = (item['quantity'] as num?)?.toDouble() ?? 0.0;
        final soldPrice = (item['actual_sold_price'] as num?)?.toDouble() ?? 0.0;
        final buyingPrice = (item['buying_price'] as num?)?.toDouble() ?? 0.0;
        final lineTotal = soldPrice * quantity;
        final profit = (soldPrice - buyingPrice) * quantity;
        totalProfit += profit;

        rows.add([
          saleDateLabel,
          itemNames[item['item_id']] ?? 'Unknown item',
          quantity.truncateToDouble() == quantity ? quantity.toInt().toString() : quantity.toStringAsFixed(2),
          soldPrice.toStringAsFixed(2),
          lineTotal.toStringAsFixed(2),
          profit.toStringAsFixed(2),
          cashierName,
          paymentMethod,
          mpesaCode,
          cashAmount.toStringAsFixed(2),
          mpesaAmount.toStringAsFixed(2),
        ]);
      }
    }

    final commissionLogs = await _db.query('cash_logs', where: 'type = ?', whereArgs: ['commission']);
    for (var log in commissionLogs) {
      final createdAt = log['created_at'] as int?;
      if (createdAt == null) continue;
      if (!_isWithinRange(createdAt, startDate, endDate)) continue;
      totalCommissionPaid += (log['amount'] as num?)?.toDouble() ?? 0.0;
    }

    final reportPeriod = (startDate != null && endDate != null)
        ? 'Period: ${DateFormat.yMMMMd().format(startDate)} - ${DateFormat.yMMMMd().format(endDate)}'
        : 'Period: All Time';

    final filename = '${_sanitizeFileName(title)}.pdf';

    final logoBytes = await rootBundle.load('assets/images/logo.png');
    final logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          margin: const pw.EdgeInsets.all(32),
          theme: pw.ThemeData.withFont(base: _baseFont),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 10, color: pdf_lib.PdfColors.grey600),
          ),
        ),
        build: (context) => [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Image(logoImage, width: 120, height: 120, fit: pw.BoxFit.contain),
              ),
              pw.SizedBox(height: 10),
              pw.Text(businessName, style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.Text(location, style: pw.TextStyle(fontSize: 14)),
              pw.SizedBox(height: 10),
              pw.Divider(),
              pw.SizedBox(height: 10),
              pw.Text(title, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              pw.Text(reportPeriod, style: pw.TextStyle(fontSize: 12)),
              pw.SizedBox(height: 20),
              pw.Text('Summary', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _buildSummaryTile('Sales Count', filteredSales.length.toString()),
                  _buildSummaryTile('Total Sales', 'KSh ${totalSales.toStringAsFixed(2)}'),
                  _buildSummaryTile('Total Cash', 'KSh ${totalCash.toStringAsFixed(2)}'),
                  _buildSummaryTile('Total M-Pesa', 'KSh ${totalMpesa.toStringAsFixed(2)}'),
                  _buildSummaryTile('Total Profit', 'KSh ${totalProfit.toStringAsFixed(2)}'),
                  _buildSummaryTile('Commission Paid', 'KSh ${totalCommissionPaid.toStringAsFixed(2)}'),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Text('Detailed Line Items', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
            ],
          ),
          _buildDetailedTable(rows),
        ],
      ),
    );

    await Printing.sharePdf(bytes: await pdf.save(), filename: filename);
  }

  pw.Widget _buildSummaryTile(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: pdf_lib.PdfColors.grey300, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(value, style: pw.TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  pw.Widget _buildDetailedTable(List<List<String>> rows) {
    if (rows.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 20, horizontal: 8),
        child: pw.Text('No sales data available for this period.', style: pw.TextStyle(fontSize: 12)),
      );
    }

    return pw.TableHelper.fromTextArray(
      border: pw.TableBorder.all(color: pdf_lib.PdfColors.grey300, width: 0.5),
      headerDecoration: pw.BoxDecoration(color: pdf_lib.PdfColors.grey200),
      headerHeight: 24,
      cellHeight: 22,
      headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
      cellStyle: pw.TextStyle(fontSize: 9),
      cellAlignment: pw.Alignment.centerLeft,
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerLeft,
        7: pw.Alignment.centerLeft,
        8: pw.Alignment.centerLeft,
        9: pw.Alignment.centerRight,
        10: pw.Alignment.centerRight,
      },
      headers: const [
        'Date',
        'Item',
        'Qty',
        'Unit Price',
        'Line Total',
        'Profit',
        'Cashier',
        'Payment',
        'M-Pesa Code',
        'Cash',
        'M-Pesa',
      ],
      data: rows,
      columnWidths: {
        0: const pw.FlexColumnWidth(1.2),
        1: const pw.FlexColumnWidth(2.5),
        2: const pw.FlexColumnWidth(0.8),
        3: const pw.FlexColumnWidth(1),
        4: const pw.FlexColumnWidth(1),
        5: const pw.FlexColumnWidth(1),
        6: const pw.FlexColumnWidth(1.5),
        7: const pw.FlexColumnWidth(1.2),
        8: const pw.FlexColumnWidth(1.2),
        9: const pw.FlexColumnWidth(1),
        10: const pw.FlexColumnWidth(1),
      },
    );
  }
}
