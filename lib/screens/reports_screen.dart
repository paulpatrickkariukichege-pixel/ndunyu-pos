import 'package:flutter/material.dart';
import '../services/report_service.dart';

class ReportsScreen extends StatelessWidget {
  ReportsScreen({super.key});

  final ReportService _reportService = ReportService();

  Future<void> _generateDailyReport(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date != null) {
      await _reportService.generateDetailedSalesReport(
        startDate: date,
        endDate: date,
        title: 'Daily Sales Report - ${date.toLocal().toString().split(' ')[0]}',
      );
    }
  }

  Future<void> _generateMonthlyReport() async {
    final now = DateTime.now();
    final firstDay = DateTime(now.year, now.month, 1);
    final lastDay = DateTime(now.year, now.month + 1, 0);
    await _reportService.generateDetailedSalesReport(
      startDate: firstDay,
      endDate: lastDay,
      title: 'Monthly Sales Report - ${now.month}/${now.year}',
    );
  }

  Future<void> _generateYearlyReport() async {
    final now = DateTime.now();
    final firstDay = DateTime(now.year, 1, 1);
    final lastDay = DateTime(now.year, 12, 31);
    await _reportService.generateDetailedSalesReport(
      startDate: firstDay,
      endDate: lastDay,
      title: 'Yearly Sales Report - ${now.year}',
    );
  }

  Future<void> _generateAllReport() async {
    await _reportService.generateDetailedSalesReport(title: 'All Sales Report');
  }

  Future<void> _generateProfitReport() async {
    await _reportService.generateDetailedSalesReport(
      title: 'Profit & Commission Summary (All Time)',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              onPressed: () => _generateDailyReport(context),
              icon: const Icon(Icons.today),
              label: const Text('Daily Sales Report'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(250, 50)),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _generateMonthlyReport,
              icon: const Icon(Icons.calendar_month),
              label: const Text('Monthly Sales Report'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(250, 50)),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _generateYearlyReport,
              icon: const Icon(Icons.calendar_today),
              label: const Text('Yearly Sales Report'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(250, 50)),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _generateAllReport,
              icon: const Icon(Icons.list_alt),
              label: const Text('All Sales Report'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(250, 50)),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _generateProfitReport,
              icon: const Icon(Icons.analytics),
              label: const Text('Profit & Commission Summary'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(250, 50)),
            ),
          ],
        ),
      ),
    );
  }
}
