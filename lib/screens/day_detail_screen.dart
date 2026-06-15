import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/database_service.dart';
import '../core/theme.dart';

class DayDetailScreen extends StatefulWidget {
  final Map<String, dynamic> data;

  const DayDetailScreen({super.key, required this.data});

  @override
  State<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends State<DayDetailScreen> {
  final DatabaseService _dbService = DatabaseService();
  late Map<String, dynamic> _currentData;

  @override
  void initState() {
    super.initState();
    _currentData = widget.data;
  }

  void _showEditBottomSheet() {
    final fuelController = TextEditingController(text: _currentData['fuelExpense'].toString());
    final returnsController = TextEditingController(text: _currentData['totalEarnings'].toString());
    final hoursController = TextEditingController(text: (_currentData['hoursDriven'] ?? 0).toString());
    final timingController = TextEditingController(text: _currentData['timing'] ?? '');
    final dateStr = _currentData['date'];

    Future<void> selectTiming() async {
      final TimeOfDay? startTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        helpText: 'Select Shift Start Time',
      );
      if (startTime == null || !context.mounted) return;

      final TimeOfDay? endTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        helpText: 'Select Shift End Time',
      );
      if (endTime == null || !context.mounted) return;

      timingController.text = '${startTime.format(context)} - ${endTime.format(context)}';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit Record ($dateStr)',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: hoursController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Hours Driven', prefixIcon: Icon(Icons.timer)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: timingController,
                readOnly: true,
                onTap: selectTiming,
                decoration: const InputDecoration(labelText: 'Shift Timing', prefixIcon: Icon(Icons.access_time), hintText: 'Tap to select'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: returnsController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Total Returns', prefixText: '₹ '),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: fuelController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Fuel Expense', prefixText: '₹ '),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () async {
                  final fuel = double.tryParse(fuelController.text) ?? 0.0;
                  final returns = double.tryParse(returnsController.text) ?? 0.0;
                  final hours = double.tryParse(hoursController.text) ?? 0.0;
                  final timing = timingController.text.trim();
                  
                  // Update local state to reflect immediately
                  setState(() {
                    _currentData = {
                      'date': dateStr,
                      'fuelExpense': fuel,
                      'totalEarnings': returns,
                      'hoursDriven': hours,
                      'timing': timing.isEmpty ? null : timing,
                      'profit': returns - fuel,
                    };
                  });

                  await _dbService.saveDailyRecord(fuel, returns, hours, dateStr: dateStr, timing: timing.isEmpty ? null : timing);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Update'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = _currentData['date'];
    final displayDate = DateFormat('EEEE, MMM d, yyyy').format(DateFormat('yyyy-MM-dd').parse(dateStr));
    
    final profit = (_currentData['profit'] ?? 0.0).toDouble();
    final fuel = (_currentData['fuelExpense'] ?? 0.0).toDouble();
    final returns = (_currentData['totalEarnings'] ?? 0.0).toDouble();
    final hours = (_currentData['hoursDriven'] ?? 0.0).toDouble();
    final timing = _currentData['timing'] as String?;

    // Prevent crashing if everything is zero
    final hasData = returns > 0 || fuel > 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Day Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.redAccent),
            onPressed: () {
              showDialog(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Delete Record'),
                  content: const Text('Are you sure you want to delete this record? This action cannot be undone.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('CANCEL'),
                    ),
                    TextButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext); // Close dialog
                        await _dbService.deleteRecord(dateStr);
                        if (mounted) Navigator.pop(context); // Go back to history screen using outer context
                      },
                      child: const Text('DELETE', style: TextStyle(color: Colors.redAccent)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Text(
                displayDate,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 32),
            
            // PIE CHART
            if (hasData)
              SizedBox(
                height: 200,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 40,
                    sections: [
                      PieChartSectionData(
                        color: Colors.redAccent,
                        value: fuel,
                        title: 'Fuel\n${((fuel / returns) * 100).toStringAsFixed(0)}%',
                        radius: 50,
                        titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      PieChartSectionData(
                        color: profit >= 0 ? Colors.green : Colors.redAccent,
                        value: profit > 0 ? profit : 0,
                        title: 'Profit\n${profit > 0 ? ((profit / returns) * 100).toStringAsFixed(0) : 0}%',
                        radius: 50,
                        titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              )
            else
              const SizedBox(
                height: 200,
                child: Center(child: Text("No financial data to chart yet.")),
              ),
              
            const SizedBox(height: 32),

            // DETAILS SPREADSHEET (Cards)
            const Text(
              'Statistics',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE0E0E0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildStatRow('Total Returns', '₹${returns.toStringAsFixed(2)}', AppTheme.primaryYellow),
                    const Divider(height: 24),
                    _buildStatRow('Fuel Expense', '₹${fuel.toStringAsFixed(2)}', Colors.redAccent),
                    const Divider(height: 24),
                    _buildStatRow('Hours Driven', '$hours hrs', Colors.black54),
                    if (timing != null && timing.isNotEmpty) ...[
                      const Divider(height: 24),
                      _buildStatRow('Shift Timing', timing, Colors.black54),
                    ],
                    const Divider(height: 24),
                    _buildStatRow(
                      'Net Profit', 
                      '₹${profit.toStringAsFixed(2)}', 
                      profit >= 0 ? Colors.green : Colors.redAccent, 
                      isBold: true
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // EDIT BUTTON
            ElevatedButton.icon(
              onPressed: _showEditBottomSheet,
              icon: const Icon(Icons.edit),
              label: const Text('EDIT RECORD'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.black,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, Color valueColor, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
