import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../services/database_service.dart';
import 'day_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

enum HistoryFilter { allTime, thisWeek, thisMonth }

class _HistoryScreenState extends State<HistoryScreen> {
  final DatabaseService _dbService = DatabaseService();
  HistoryFilter _currentFilter = HistoryFilter.allTime;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _allRecordsStream;

  @override
  void initState() {
    super.initState();
    _allRecordsStream = _dbService.streamAllRecords();
  }

  bool _isRecordInFilter(String dateStr) {
    if (_currentFilter == HistoryFilter.allTime) return true;

    final recordDate = DateFormat('yyyy-MM-dd').parse(dateStr);
    final now = DateTime.now();

    if (_currentFilter == HistoryFilter.thisMonth) {
      return recordDate.year == now.year && recordDate.month == now.month;
    } else if (_currentFilter == HistoryFilter.thisWeek) {
      // Consider "This Week" as the last 7 days including today
      final difference = now.difference(recordDate).inDays;
      return difference >= 0 && difference < 7;
    }
    return true;
  }

  // Edit logic moved to DayDetailScreen

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tracker History'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _allRecordsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No records found."));
          }

          final allDocs = snapshot.data!.docs;
          
          // Filter documents
          final filteredDocs = allDocs.where((doc) {
            final data = doc.data();
            return _isRecordInFilter(data['date']);
          }).toList();

          // Calculate total metrics for filtered
          double totalProfit = 0;
          double totalFuel = 0;
          double totalReturns = 0;
          double totalHours = 0;
          for (var doc in filteredDocs) {
            final data = doc.data();
            totalProfit += (data['profit'] ?? 0) as num;
            totalFuel += (data['fuelExpense'] ?? 0) as num;
            totalReturns += (data['totalEarnings'] ?? 0) as num;
            totalHours += (data['hoursDriven'] ?? 0) as num;
          }

          return Column(
            children: [
              // Filter and Totals Header
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: Column(
                  children: [
                    SegmentedButton<HistoryFilter>(
                      segments: const [
                        ButtonSegment(value: HistoryFilter.thisWeek, label: Text('Week')),
                        ButtonSegment(value: HistoryFilter.thisMonth, label: Text('Month')),
                        ButtonSegment(value: HistoryFilter.allTime, label: Text('All Time')),
                      ],
                      selected: {_currentFilter},
                      onSelectionChanged: (Set<HistoryFilter> newSelection) {
                        setState(() {
                          _currentFilter = newSelection.first;
                        });
                      },
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.black; // Minimal black selection
                          }
                          return Colors.transparent;
                        }),
                        foregroundColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.white;
                          }
                          return Colors.black;
                        }),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(child: _buildDashboardCard('Total Returns', '₹${totalReturns.toStringAsFixed(0)}', const Color(0xFFD4AA00))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildDashboardCard('Total Fuel', '₹${totalFuel.toStringAsFixed(0)}', Colors.redAccent)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildDashboardCard('Total Hours', '${totalHours.toStringAsFixed(1)}h', Colors.black87)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildDashboardCard('Total Profit', '₹${totalProfit.toStringAsFixed(0)}', totalProfit >= 0 ? Colors.green : Colors.redAccent)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Recent Drives', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFEEEEEE)),
              // List of Records
              Expanded(
                child: ListView.separated(
                  itemCount: filteredDocs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                  itemBuilder: (context, index) {
                    final data = filteredDocs[index].data();
                    final dateStr = data['date'];
                    final profit = data['profit'] ?? 0.0;
                    final fuel = data['fuelExpense'] ?? 0.0;
                    final returns = data['totalEarnings'] ?? 0.0;
                    final hours = data['hoursDriven'] ?? 0.0;
                    final timing = data['timing'] as String?;

                    return Dismissible(
                      key: Key(dateStr),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      confirmDismiss: (direction) async {
                        return await showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: const Text("Confirm"),
                              content: const Text("Are you sure you wish to delete this record?"),
                              actions: [
                                TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text("CANCEL")),
                                TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text("DELETE", style: TextStyle(color: Colors.red))),
                              ],
                            );
                          },
                        );
                      },
                      onDismissed: (direction) {
                        _dbService.deleteRecord(dateStr);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Record deleted')));
                      },
                      child: ListTile(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => DayDetailScreen(data: data),
                            ),
                          );
                        },
                        title: Text(
                          DateFormat('MMM d, yyyy').format(DateFormat('yyyy-MM-dd').parse(dateStr)),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: RichText(
                          text: TextSpan(
                            style: const TextStyle(color: Colors.black87, fontSize: 14),
                            children: [
                              const TextSpan(text: 'Returns: '),
                              TextSpan(text: '₹$returns', style: const TextStyle(color: Color(0xFFD4AA00), fontWeight: FontWeight.bold)),
                              const TextSpan(text: ' | Fuel: '),
                              TextSpan(text: '₹$fuel', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                              TextSpan(text: ' | Hrs: $hours'),
                              if (timing != null && timing.isNotEmpty)
                                TextSpan(text: ' ($timing)'),
                            ],
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '₹${profit.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: profit >= 0 ? Colors.green : Colors.redAccent,
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: Colors.grey),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDashboardCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
