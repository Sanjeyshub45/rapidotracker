import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../services/database_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final DatabaseService _dbService = DatabaseService();
  
  final TextEditingController _fuelController = TextEditingController();
  final TextEditingController _returnsController = TextEditingController();
  final TextEditingController _hoursController = TextEditingController();
  final TextEditingController _timingController = TextEditingController();
  
  final ValueNotifier<double> _profitNotifier = ValueNotifier(0.0);
  bool _isLoading = false;
  bool _isInit = false;
  
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _todayRecordStream;

  @override
  void initState() {
    super.initState();
    _todayRecordStream = _dbService.streamTodayRecord();
    _fuelController.addListener(_calculateProfit);
    _returnsController.addListener(_calculateProfit);
  }

  @override
  void dispose() {
    _fuelController.dispose();
    _returnsController.dispose();
    _hoursController.dispose();
    _timingController.dispose();
    _profitNotifier.dispose();
    super.dispose();
  }

  void _calculateProfit() {
    final fuel = double.tryParse(_fuelController.text) ?? 0.0;
    final returns = double.tryParse(_returnsController.text) ?? 0.0;
    _profitNotifier.value = returns - fuel;
  }

  Future<void> _selectTiming() async {
    final TimeOfDay? startTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: 'Select Shift Start Time',
    );
    if (startTime == null || !mounted) return;

    final TimeOfDay? endTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: 'Select Shift End Time',
    );
    if (endTime == null || !mounted) return;

    final startStr = startTime.format(context);
    final endStr = endTime.format(context);
    
    setState(() {
      _timingController.text = '$startStr - $endStr';
    });
  }

  Future<void> _saveData() async {
    final fuel = double.tryParse(_fuelController.text) ?? 0.0;
    final returns = double.tryParse(_returnsController.text) ?? 0.0;
    final hours = double.tryParse(_hoursController.text) ?? 0.0;
    final timing = _timingController.text.trim();

    setState(() => _isLoading = true);
    try {
      await _dbService.saveDailyRecord(fuel, returns, hours, timing: timing.isEmpty ? null : timing);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Record saved successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving data: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rapido Tracker', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: StreamBuilder(
        stream: _todayRecordStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !_isInit) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasData && snapshot.data!.exists && !_isInit) {
            final data = snapshot.data!.data()!;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _fuelController.text = (data['fuelExpense'] ?? 0).toString();
                _returnsController.text = (data['totalEarnings'] ?? 0).toString();
                _hoursController.text = (data['hoursDriven'] ?? 0).toString();
                _timingController.text = data['timing'] ?? '';
                _isInit = true; // prevent overwriting user edits after initial load
              }
            });
          } else if (!_isInit) {
            _isInit = true; // No data exists yet
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDateHeader(),
                const SizedBox(height: 32),
                _buildSummaryCard(),
                const SizedBox(height: 32),
                _buildInputForm(),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _isLoading ? null : _saveData,
                  child: _isLoading 
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) 
                    : const Text('SAVE RECORD'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDateHeader() {
    final today = DateFormat('EEEE, MMM d, yyyy').format(DateTime.now());
    return Center(
      child: Text(
        today,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: const BoxDecoration(
        color: Colors.black, // Stark black
        borderRadius: BorderRadius.zero, // Brutalist flat corners
      ),
      child: Column(
        children: [
          const Text(
            'TODAY\'S PROFIT',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              letterSpacing: 2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<double>(
            valueListenable: _profitNotifier,
            builder: (context, profit, _) {
              return Text(
                '₹${profit.toStringAsFixed(2)}',
                style: TextStyle(
                  color: profit >= 0 ? Colors.green : Colors.redAccent,
                  fontSize: 48,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -1,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInputForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Hours Driven',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _hoursController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.timer),
            hintText: '0.0',
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Shift Timing (e.g., 4 PM - 8 PM)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _timingController,
          readOnly: true,
          onTap: _selectTiming,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.access_time),
            hintText: 'Tap to select start & end time',
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Total Returns (from Rapido)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _returnsController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: '₹ ',
            hintText: '0.00',
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Fuel Expense',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _fuelController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: '₹ ',
            hintText: '0.00',
          ),
        ),
      ],
    );
  }
}
