import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_html/html.dart' as html;

import 'package:salonappweb/config/app_config.dart';
import 'package:salonappweb/constants.dart';
import 'package:salonappweb/ui/common/drawer_dashboard.dart';

// Full expense-recording screen ("Ghi chi"), wired to the test backend
// expense API (GET/POST/PUT/DELETE /api/expenses, /api/expenses/income,
// /api/expenses/recurring). Admin token from SharedPreferences key 'token'.
// UI in Vietnamese, currency £. No "người chi" field anywhere.

const List<String> expenseCategories = [
  'Vật tư',
  'Thuê mặt bằng',
  'Điện nước',
  'Lương nhân viên',
  'Quảng cáo',
  'Khác',
];

const List<String> incomeCategories = [
  'Dịch vụ',
  'Bán lẻ',
  'Khác',
];

const String sessionExpiredMessage =
    'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.';

class _ApiException implements Exception {
  final int statusCode;
  final String message;
  _ApiException(this.statusCode, this.message);
  @override
  String toString() => message;
}

String _fmtMoney(num value) => '£${value.toStringAsFixed(2)}';

String _monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

String _dateKey(DateTime d) =>
    '${_monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

String _displayDate(String iso) {
  // 'YYYY-MM-DD' -> 'dd/MM/yyyy'
  final parts = iso.split('-');
  if (parts.length != 3) return iso;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}

String _weekdayVi(DateTime d) {
  const names = [
    'Thứ 2',
    'Thứ 3',
    'Thứ 4',
    'Thứ 5',
    'Thứ 6',
    'Thứ 7',
    'Chủ nhật',
  ];
  return names[d.weekday - 1];
}

String _csvEscape(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

class _ExpensesApi {
  static const String _base = '${AppConfig.api_url}/api/expenses';

  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  dynamic _decode(http.Response response) {
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } catch (_) {
      body = null;
    }
    if (response.statusCode == 401) {
      throw _ApiException(401, sessionExpiredMessage);
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    String message = 'Lỗi ${response.statusCode}';
    if (body is Map && body['message'] != null) {
      message = body['message'].toString();
    }
    throw _ApiException(response.statusCode, message);
  }

  Future<Map<String, dynamic>> getMonth(String month) async {
    final response = await http.get(
      Uri.parse('$_base?month=$month'),
      headers: await _headers(),
    );
    return (_decode(response) as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> getIncomeMonth(String month) async {
    final response = await http.get(
      Uri.parse('$_base/income?month=$month'),
      headers: await _headers(),
    );
    return (_decode(response) as Map).cast<String, dynamic>();
  }

  Future<List<Map<String, dynamic>>> getRecurring() async {
    final data = await _decode(await http.get(
      Uri.parse('$_base/recurring'),
      headers: await _headers(),
    )) as Map;
    final list = (data['recurring'] as List? ?? []);
    return list.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<Map<String, dynamic>> getExpense(int pkey) async {
    final data = await _decode(await http.get(
      Uri.parse('$_base/$pkey'),
      headers: await _headers(),
    ));
    if (data is Map) return data.cast<String, dynamic>();
    return {'pkey': pkey};
  }

  Future<void> createExpense(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse(_base),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> updateExpense(int pkey, Map<String, dynamic> body) async {
    final response = await http.put(
      Uri.parse('$_base/$pkey'),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> deleteExpense(int pkey) async {
    final response = await http.delete(
      Uri.parse('$_base/$pkey'),
      headers: await _headers(),
    );
    _decode(response);
  }

  Future<void> createIncome(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('$_base/income'),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> updateIncome(int pkey, Map<String, dynamic> body) async {
    final response = await http.put(
      Uri.parse('$_base/income/$pkey'),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> deleteIncome(int pkey) async {
    final response = await http.delete(
      Uri.parse('$_base/income/$pkey'),
      headers: await _headers(),
    );
    _decode(response);
  }

  Future<void> createRecurring(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('$_base/recurring'),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> updateRecurring(int pkey, Map<String, dynamic> body) async {
    final response = await http.put(
      Uri.parse('$_base/recurring/$pkey'),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> deleteRecurring(int pkey) async {
    final response = await http.delete(
      Uri.parse('$_base/recurring/$pkey'),
      headers: await _headers(),
    );
    _decode(response);
  }

  Future<void> recordRecurring(int pkey, {String? expenseDate}) async {
    final response = await http.post(
      Uri.parse('$_base/recurring/$pkey/record'),
      headers: await _headers(),
      body: jsonEncode({
        if (expenseDate != null) 'expense_date': expenseDate,
      }),
    );
    _decode(response);
  }
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen>
    with SingleTickerProviderStateMixin {
  final _api = _ExpensesApi();
  late final TabController _tabController;

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _expenses = [];
  List<Map<String, dynamic>> _income = [];
  List<Map<String, dynamic>> _recurring = [];
  num _totalExpenseMonth = 0;
  num _totalExpenseYear = 0;
  num _totalIncomeMonth = 0;
  num _totalIncomeYear = 0;
  List<Map<String, dynamic>> _byCategory = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  num _asNum(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final month = _monthKey(_month);
      final results = await Future.wait([
        _api.getMonth(month),
        _api.getIncomeMonth(month),
        _api.getRecurring(),
      ]);
      final expenseData = results[0] as Map<String, dynamic>;
      final incomeData = results[1] as Map<String, dynamic>;
      final recurring = results[2] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _expenses = ((expenseData['expenses'] as List? ?? [])
                .map((e) => (e as Map).cast<String, dynamic>()))
            .toList();
        _totalExpenseMonth = _asNum(expenseData['total_month']);
        _totalExpenseYear = _asNum(expenseData['total_year']);
        _byCategory = ((expenseData['by_category'] as List? ?? [])
                .map((e) => (e as Map).cast<String, dynamic>()))
            .toList();
        _income = ((incomeData['income'] as List? ?? [])
                .map((e) => (e as Map).cast<String, dynamic>()))
            .toList();
        _totalIncomeMonth = _asNum(incomeData['total_month']);
        _totalIncomeYear = _asNum(incomeData['total_year']);
        _recurring = recurring;
        _loading = false;
      });
    } on _ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không tải được dữ liệu: $e';
      });
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
    });
    _loadAll();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  Future<bool> _confirmDelete(String title, String content) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteExpense(Map<String, dynamic> item) async {
    final ok = await _confirmDelete(
      'Xóa khoản chi',
      'Xóa "${item['name']}" (${_fmtMoney(_asNum(item['amount']))})?',
    );
    if (!ok) return;
    try {
      await _api.deleteExpense(item['pkey'] as int);
      _showSnack('Đã xóa khoản chi.');
      await _loadAll();
    } on _ApiException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Xóa thất bại: $e', isError: true);
    }
  }

  Future<void> _deleteIncome(Map<String, dynamic> item) async {
    final ok = await _confirmDelete(
      'Xóa khoản thu',
      'Xóa "${item['name']}" (${_fmtMoney(_asNum(item['amount']))})?',
    );
    if (!ok) return;
    try {
      await _api.deleteIncome(item['pkey'] as int);
      _showSnack('Đã xóa khoản thu.');
      await _loadAll();
    } on _ApiException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Xóa thất bại: $e', isError: true);
    }
  }

  Future<void> _deleteRecurring(Map<String, dynamic> item) async {
    final ok = await _confirmDelete(
      'Xóa khoản chi lặp lại',
      'Xóa "${item['name']}" (${_fmtMoney(_asNum(item['amount']))}/tháng)?',
    );
    if (!ok) return;
    try {
      await _api.deleteRecurring(item['pkey'] as int);
      _showSnack('Đã xóa khoản chi lặp lại.');
      await _loadAll();
    } on _ApiException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Xóa thất bại: $e', isError: true);
    }
  }

  Future<void> _recordRecurring(Map<String, dynamic> item) async {
    try {
      await _api.recordRecurring(
        item['pkey'] as int,
        expenseDate: _dateKey(DateTime.now()),
      );
      _showSnack('Đã ghi "${item['name']}" vào chi tiêu tháng này.');
      await _loadAll();
    } on _ApiException catch (e) {
      if (e.statusCode == 409) {
        _showSnack('Khoản này đã ghi tháng này rồi.', isError: true);
      } else {
        _showSnack(e.message, isError: true);
      }
    } catch (e) {
      _showSnack('Ghi thất bại: $e', isError: true);
    }
  }

  Future<void> _toggleRecurringActive(
      Map<String, dynamic> item, bool active) async {
    try {
      await _api.updateRecurring(item['pkey'] as int, {
        'name': item['name'],
        'amount': _asNum(item['amount']),
        'category': item['category'],
        'day_of_month': item['day_of_month'],
        'note': item['note'],
        'active': active ? 1 : 0,
      });
      await _loadAll();
    } on _ApiException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Cập nhật thất bại: $e', isError: true);
    }
  }

  Future<void> _openExpenseDialog({Map<String, dynamic>? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _ExpenseFormDialog(
        api: _api,
        existing: existing,
        defaultDate: DateTime.now(),
      ),
    );
    if (saved == true) {
      _showSnack(existing == null ? 'Đã thêm khoản chi.' : 'Đã cập nhật khoản chi.');
      await _loadAll();
    }
  }

  Future<void> _openIncomeDialog({Map<String, dynamic>? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _IncomeFormDialog(
        api: _api,
        existing: existing,
        defaultDate: DateTime.now(),
      ),
    );
    if (saved == true) {
      _showSnack(existing == null ? 'Đã thêm khoản thu.' : 'Đã cập nhật khoản thu.');
      await _loadAll();
    }
  }

  Future<void> _openRecurringDialog({Map<String, dynamic>? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _RecurringFormDialog(
        api: _api,
        existing: existing,
      ),
    );
    if (saved == true) {
      _showSnack(
          existing == null ? 'Đã thêm khoản chi lặp lại.' : 'Đã cập nhật khoản chi lặp lại.');
      await _loadAll();
    }
  }

  void _exportCsv() {
    final month = _monthKey(_month);
    final buffer = StringBuffer();
    buffer.writeln('Loai,Ngay,Ten,Danh muc,So tien (£),Ghi chu');
    for (final e in _expenses) {
      buffer.writeln([
        'Chi',
        _csvEscape(e['expense_date']?.toString() ?? ''),
        _csvEscape(e['name']?.toString() ?? ''),
        _csvEscape(e['category']?.toString() ?? ''),
        _asNum(e['amount']).toStringAsFixed(2),
        _csvEscape(e['note']?.toString() ?? ''),
      ].join(','));
    }
    for (final i in _income) {
      buffer.writeln([
        'Thu',
        _csvEscape(i['income_date']?.toString() ?? ''),
        _csvEscape(i['name']?.toString() ?? ''),
        _csvEscape(i['category']?.toString() ?? ''),
        _asNum(i['amount']).toStringAsFixed(2),
        _csvEscape(i['note']?.toString() ?? ''),
      ].join(','));
    }
    buffer.writeln('');
    buffer.writeln('Tong chi thang,${_totalExpenseMonth.toStringAsFixed(2)}');
    buffer.writeln('Tong thu thang,${_totalIncomeMonth.toStringAsFixed(2)}');
    buffer.writeln(
        'Lai/lo thang,${(_totalIncomeMonth - _totalExpenseMonth).toStringAsFixed(2)}');
    buffer.writeln('Tong chi nam,${_totalExpenseYear.toStringAsFixed(2)}');
    final blob = html.Blob([buffer.toString()], 'text/csv;charset=utf-8');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..download = 'chi-tieu-$month.csv'
      ..click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);
    _showSnack('Đã tải file chi-tieu-$month.csv.');
  }

  void _exportPdf() {
    final profitLoss = _totalIncomeMonth - _totalExpenseMonth;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Báo cáo tháng ${_month.month}/${_month.year}'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Tổng chi tháng: ${_fmtMoney(_totalExpenseMonth)}'),
                Text('Tổng thu tháng: ${_fmtMoney(_totalIncomeMonth)}'),
                Text(
                  'Lãi/lỗ tháng: ${_fmtMoney(profitLoss)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: profitLoss >= 0 ? Colors.green : Colors.red,
                  ),
                ),
                Text('Tổng chi năm ${_month.year}: ${_fmtMoney(_totalExpenseYear)}'),
                Text('Tổng thu năm ${_month.year}: ${_fmtMoney(_totalIncomeYear)}'),
                const SizedBox(height: 12),
                const Text('Chi theo danh mục',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                ..._byCategory.map((c) => Text(
                    '${c['category']}: ${_fmtMoney(_asNum(c['total']))}')),
                const SizedBox(height: 12),
                const Text('Khoản chi',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                if (_expenses.isEmpty) const Text('Không có khoản chi nào.'),
                ..._expenses.map((e) => Text(
                    '${_displayDate(e['expense_date']?.toString() ?? '')} — ${e['name']} (${e['category']}): ${_fmtMoney(_asNum(e['amount']))}')),
                const SizedBox(height: 12),
                const Text('Khoản thu',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                if (_income.isEmpty) const Text('Không có khoản thu nào.'),
                ..._income.map((i) => Text(
                    '${_displayDate(i['income_date']?.toString() ?? '')} — ${i['name']} (${i['category']}): ${_fmtMoney(_asNum(i['amount']))}')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Đóng'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              html.window.print();
            },
            icon: const Icon(Icons.print),
            label: const Text('In / Lưu PDF'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const color = Color(COLOR_PRIMARY);
    final profitLoss = _totalIncomeMonth - _totalExpenseMonth;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ghi chi'),
        backgroundColor: color,
      ),
      drawer: const AppDrawerDashboard(),
      floatingActionButton: _loading || _error != null
          ? null
          : FloatingActionButton(
              backgroundColor: color,
              onPressed: () {
                if (_tabController.index == 1) {
                  _openIncomeDialog();
                } else if (_tabController.index == 2) {
                  _openRecurringDialog();
                } else {
                  _openExpenseDialog();
                }
              },
              child: const Icon(Icons.add, color: Colors.white),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.red)),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadAll,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    // Month navigator
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: () => _changeMonth(-1),
                          ),
                          Text(
                            'Tháng ${_month.month}/${_month.year}',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: () => _changeMonth(1),
                          ),
                        ],
                      ),
                    ),
                    // Summary cards
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _summaryCard('Tổng chi tháng',
                              _fmtMoney(_totalExpenseMonth), Colors.red),
                          _summaryCard('Tổng thu tháng',
                              _fmtMoney(_totalIncomeMonth), Colors.green),
                          _summaryCard(
                              'Lãi/lỗ tháng',
                              _fmtMoney(profitLoss),
                              profitLoss >= 0 ? Colors.green : Colors.red),
                          _summaryCard('Tổng chi năm ${_month.year}',
                              _fmtMoney(_totalExpenseYear), Colors.black87),
                        ],
                      ),
                    ),
                    // Category totals
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Chi theo danh mục',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                              const SizedBox(height: 6),
                              if (_byCategory.isEmpty)
                                const Text('Chưa có khoản chi nào trong tháng này.'),
                              ..._byCategory.map((c) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 2.0),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(c['category']?.toString() ?? ''),
                                        Text(
                                            _fmtMoney(_asNum(c['total'])),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Export buttons
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _exportCsv,
                              icon: const Icon(Icons.file_download),
                              label: const Text('Xuất Excel (CSV)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _exportPdf,
                              icon: const Icon(Icons.picture_as_pdf),
                              label: const Text('Xuất PDF'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TabBar(
                      controller: _tabController,
                      labelColor: color,
                      tabs: const [
                        Tab(text: 'Chi tiêu'),
                        Tab(text: 'Khoản thu'),
                        Tab(text: 'Chi lặp lại'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildExpensesTab(),
                          _buildIncomeTab(),
                          _buildRecurringTab(),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pushReplacementNamed(context, '/dashboard');
                        },
                        child: const Text('Quay lại Dashboard'),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _summaryCard(String label, String value, Color valueColor) {
    return Card(
      child: Container(
        width: 150,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: valueColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildExpensesTab() {
    if (_expenses.isEmpty) {
      return const Center(
          child: Text('Chưa có khoản chi nào trong tháng này.'));
    }
    final sorted = List<Map<String, dynamic>>.from(_expenses)
      ..sort((a, b) => (b['expense_date']?.toString() ?? '')
          .compareTo(a['expense_date']?.toString() ?? ''));
    final Map<String, List<Map<String, dynamic>>> byDay = {};
    for (final e in sorted) {
      final day = (e['expense_date']?.toString() ?? '').substring(0, 10);
      byDay.putIfAbsent(day, () => []).add(e);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return ListView.builder(
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        final items = byDay[day]!;
        final date = DateTime.tryParse(day);
        final dayTotal =
            items.fold<num>(0, (sum, e) => sum + _asNum(e['amount']));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: Colors.grey.shade200,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    date == null
                        ? _displayDate(day)
                        : '${_weekdayVi(date)}, ${_displayDate(day)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(_fmtMoney(dayTotal),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ...items.map((e) => ListTile(
                  leading: e['has_receipt'] == 1
                      ? const Icon(Icons.receipt, color: Colors.grey)
                      : const Icon(Icons.money_off, color: Colors.grey),
                  title: Text(e['name']?.toString() ?? ''),
                  subtitle: Text(
                      '${e['category'] ?? ''}${(e['note']?.toString().isNotEmpty ?? false) ? ' — ${e['note']}' : ''}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_fmtMoney(_asNum(e['amount'])),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.red),
                        onPressed: () => _deleteExpense(e),
                      ),
                    ],
                  ),
                  onTap: () => _openExpenseDialog(existing: e),
                )),
          ],
        );
      },
    );
  }

  Widget _buildIncomeTab() {
    if (_income.isEmpty) {
      return const Center(
          child: Text('Chưa có khoản thu nào trong tháng này.'));
    }
    final sorted = List<Map<String, dynamic>>.from(_income)
      ..sort((a, b) => (b['income_date']?.toString() ?? '')
          .compareTo(a['income_date']?.toString() ?? ''));
    final Map<String, List<Map<String, dynamic>>> byDay = {};
    for (final i in sorted) {
      final day = (i['income_date']?.toString() ?? '').substring(0, 10);
      byDay.putIfAbsent(day, () => []).add(i);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return ListView.builder(
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        final items = byDay[day]!;
        final date = DateTime.tryParse(day);
        final dayTotal =
            items.fold<num>(0, (sum, e) => sum + _asNum(e['amount']));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: Colors.grey.shade200,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    date == null
                        ? _displayDate(day)
                        : '${_weekdayVi(date)}, ${_displayDate(day)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(_fmtMoney(dayTotal),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ...items.map((i) => ListTile(
                  leading: const Icon(Icons.account_balance_wallet,
                      color: Colors.green),
                  title: Text(i['name']?.toString() ?? ''),
                  subtitle: Text(
                      '${i['category'] ?? ''}${(i['note']?.toString().isNotEmpty ?? false) ? ' — ${i['note']}' : ''}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_fmtMoney(_asNum(i['amount'])),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.red),
                        onPressed: () => _deleteIncome(i),
                      ),
                    ],
                  ),
                  onTap: () => _openIncomeDialog(existing: i),
                )),
          ],
        );
      },
    );
  }

  Widget _buildRecurringTab() {
    if (_recurring.isEmpty) {
      return const Center(
          child: Text('Chưa có khoản chi lặp lại nào.'));
    }
    return ListView.builder(
      itemCount: _recurring.length,
      itemBuilder: (context, index) {
        final r = _recurring[index];
        final active = r['active'] == 1 || r['active'] == true;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            children: [
              ListTile(
                title: Text(r['name']?.toString() ?? ''),
                subtitle: Text(
                    'Ngày ${r['day_of_month']} hàng tháng • ${r['category'] ?? ''}'
                    '${(r['note']?.toString().isNotEmpty ?? false) ? ' • ${r['note']}' : ''}'
                    '${r['last_recorded'] != null ? '\nĐã ghi lần cuối: ${_displayDate(r['last_recorded'].toString().substring(0, 10))}' : ''}'),
                isThreeLine: r['last_recorded'] != null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_fmtMoney(_asNum(r['amount'])),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Switch(
                      value: active,
                      onChanged: (value) => _toggleRecurringActive(r, value),
                    ),
                  ],
                ),
                onTap: () => _openRecurringDialog(existing: r),
              ),
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: active ? () => _recordRecurring(r) : null,
                      icon: const Icon(Icons.check),
                      label: const Text('Ghi luôn'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _deleteRecurring(r),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Xóa'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit expense dialog (with receipt attach)
// ---------------------------------------------------------------------------

class _ExpenseFormDialog extends StatefulWidget {
  final _ExpensesApi api;
  final Map<String, dynamic>? existing;
  final DateTime defaultDate;

  const _ExpenseFormDialog({
    required this.api,
    this.existing,
    required this.defaultDate,
  });

  @override
  State<_ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends State<_ExpenseFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date;
  bool _saving = false;
  String? _error;

  // Receipt state: 'keep' | 'clear' | 'replace'
  String _receiptAction = 'keep';
  String? _receiptDataUrl;
  bool _loadingReceipt = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?['name']?.toString() ?? '');
    final amount = e?['amount'];
    _amountController = TextEditingController(
        text: amount == null ? '' : (amount as num).toString());
    _noteController = TextEditingController(text: e?['note']?.toString() ?? '');
    _category = e?['category']?.toString() ?? expenseCategories.first;
    if (!expenseCategories.contains(_category)) {
      _category = expenseCategories.last;
    }
    final dateStr = e?['expense_date']?.toString();
    _date = dateStr != null && dateStr.length >= 10
        ? DateTime.tryParse(dateStr.substring(0, 10)) ?? widget.defaultDate
        : widget.defaultDate;
    if (widget.existing != null) {
      _loadExistingReceipt();
    }
  }

  Future<void> _loadExistingReceipt() async {
    setState(() => _loadingReceipt = true);
    try {
      final full = await widget.api.getExpense(widget.existing!['pkey'] as int);
      if (!mounted) return;
      final receipt = full['receipt']?.toString();
      setState(() {
        _receiptDataUrl = (receipt != null && receipt.isNotEmpty) ? receipt : null;
        _loadingReceipt = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingReceipt = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _attachReceipt() {
    final input = html.FileUploadInputElement()
      ..accept = 'image/jpeg,image/png,image/webp';
    input.click();
    input.onChange.listen((_) {
      final file = input.files?.first;
      if (file == null) return;
      if (file.size > 2 * 1024 * 1024) {
        setState(() => _error = 'Ảnh hóa đơn quá 2MB, vui lòng chọn ảnh nhỏ hơn.');
        return;
      }
      final reader = html.FileReader();
      reader.readAsDataUrl(file);
      reader.onLoadEnd.listen((_) {
        setState(() {
          _receiptDataUrl = reader.result as String?;
          _receiptAction = 'replace';
          _error = null;
        });
      });
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Số tiền phải lớn hơn 0.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'name': _nameController.text.trim(),
      'amount': amount,
      'expense_date': _dateKey(_date),
      'category': _category,
      'note': _noteController.text.trim(),
    };
    if (widget.existing == null) {
      if (_receiptDataUrl != null) body['receipt'] = _receiptDataUrl;
    } else {
      // receipt key absent = keep, null = clear, string = replace
      if (_receiptAction == 'clear') {
        body['receipt'] = null;
      } else if (_receiptAction == 'replace' && _receiptDataUrl != null) {
        body['receipt'] = _receiptDataUrl;
      }
    }
    try {
      if (widget.existing == null) {
        await widget.api.createExpense(body);
      } else {
        await widget.api
            .updateExpense(widget.existing!['pkey'] as int, body);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on _ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Lưu thất bại: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Sửa khoản chi' : 'Thêm khoản chi'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration:
                      const InputDecoration(labelText: 'Tên khoản chi *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Nhập tên khoản chi' : null,
                ),
                TextFormField(
                  controller: _amountController,
                  decoration:
                      const InputDecoration(labelText: 'Số tiền (£) *'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    if (n == null || n <= 0) return 'Nhập số tiền hợp lệ';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text('Ngày: ${_displayDate(_dateKey(_date))}'),
                    ),
                    TextButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: const Text('Chọn ngày'),
                    ),
                  ],
                ),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Danh mục'),
                  items: expenseCategories
                      .map((c) =>
                          DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Ghi chú'),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                const Text('Hóa đơn (JPG/PNG/WebP, tối đa 2MB)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                if (_loadingReceipt)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  ),
                if (_receiptDataUrl != null)
                  Stack(
                    children: [
                      Image.network(
                        _receiptDataUrl!,
                        height: 120,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Text('Không xem được ảnh hóa đơn.'),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          onPressed: () {
                            setState(() {
                              _receiptDataUrl = null;
                              _receiptAction = 'clear';
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                OutlinedButton.icon(
                  onPressed: _attachReceipt,
                  icon: const Icon(Icons.attach_file),
                  label: Text(_receiptDataUrl == null
                      ? 'Đính kèm ảnh hóa đơn'
                      : 'Đổi ảnh hóa đơn'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Lưu'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit income dialog
// ---------------------------------------------------------------------------

class _IncomeFormDialog extends StatefulWidget {
  final _ExpensesApi api;
  final Map<String, dynamic>? existing;
  final DateTime defaultDate;

  const _IncomeFormDialog({
    required this.api,
    this.existing,
    required this.defaultDate,
  });

  @override
  State<_IncomeFormDialog> createState() => _IncomeFormDialogState();
}

class _IncomeFormDialogState extends State<_IncomeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?['name']?.toString() ?? '');
    final amount = e?['amount'];
    _amountController = TextEditingController(
        text: amount == null ? '' : (amount as num).toString());
    _noteController = TextEditingController(text: e?['note']?.toString() ?? '');
    _category = e?['category']?.toString() ?? incomeCategories.first;
    if (!incomeCategories.contains(_category)) {
      _category = incomeCategories.last;
    }
    final dateStr = e?['income_date']?.toString();
    _date = dateStr != null && dateStr.length >= 10
        ? DateTime.tryParse(dateStr.substring(0, 10)) ?? widget.defaultDate
        : widget.defaultDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Số tiền phải lớn hơn 0.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'name': _nameController.text.trim(),
      'amount': amount,
      'income_date': _dateKey(_date),
      'category': _category,
      'note': _noteController.text.trim(),
    };
    try {
      if (widget.existing == null) {
        await widget.api.createIncome(body);
      } else {
        await widget.api.updateIncome(widget.existing!['pkey'] as int, body);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on _ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Lưu thất bại: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Sửa khoản thu' : 'Thêm khoản thu'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration:
                      const InputDecoration(labelText: 'Tên khoản thu *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Nhập tên khoản thu' : null,
                ),
                TextFormField(
                  controller: _amountController,
                  decoration:
                      const InputDecoration(labelText: 'Số tiền (£) *'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    if (n == null || n <= 0) return 'Nhập số tiền hợp lệ';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text('Ngày: ${_displayDate(_dateKey(_date))}'),
                    ),
                    TextButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: const Text('Chọn ngày'),
                    ),
                  ],
                ),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Danh mục'),
                  items: incomeCategories
                      .map((c) =>
                          DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Ghi chú'),
                  maxLines: 2,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Lưu'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit recurring expense dialog
// ---------------------------------------------------------------------------

class _RecurringFormDialog extends StatefulWidget {
  final _ExpensesApi api;
  final Map<String, dynamic>? existing;

  const _RecurringFormDialog({required this.api, this.existing});

  @override
  State<_RecurringFormDialog> createState() => _RecurringFormDialogState();
}

class _RecurringFormDialogState extends State<_RecurringFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _dayController;
  late final TextEditingController _noteController;
  late String _category;
  late bool _active;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?['name']?.toString() ?? '');
    final amount = e?['amount'];
    _amountController = TextEditingController(
        text: amount == null ? '' : (amount as num).toString());
    _dayController = TextEditingController(
        text: e?['day_of_month']?.toString() ?? '1');
    _noteController = TextEditingController(text: e?['note']?.toString() ?? '');
    _category = e?['category']?.toString() ?? expenseCategories.first;
    if (!expenseCategories.contains(_category)) {
      _category = expenseCategories.last;
    }
    _active = e == null ? true : (e['active'] == 1 || e['active'] == true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _dayController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amountController.text.trim());
    final day = int.tryParse(_dayController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Số tiền phải lớn hơn 0.');
      return;
    }
    if (day == null || day < 1 || day > 31) {
      setState(() => _error = 'Ngày trong tháng phải từ 1 đến 31.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'name': _nameController.text.trim(),
      'amount': amount,
      'category': _category,
      'day_of_month': day,
      'note': _noteController.text.trim(),
      'active': _active ? 1 : 0,
    };
    try {
      if (widget.existing == null) {
        await widget.api.createRecurring(body);
      } else {
        await widget.api
            .updateRecurring(widget.existing!['pkey'] as int, body);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on _ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Lưu thất bại: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Sửa khoản chi lặp lại' : 'Thêm khoản chi lặp lại'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration:
                      const InputDecoration(labelText: 'Tên khoản chi *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Nhập tên khoản chi' : null,
                ),
                TextFormField(
                  controller: _amountController,
                  decoration:
                      const InputDecoration(labelText: 'Số tiền (£) *'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    if (n == null || n <= 0) return 'Nhập số tiền hợp lệ';
                    return null;
                  },
                ),
                TextFormField(
                  controller: _dayController,
                  decoration: const InputDecoration(
                      labelText: 'Ngày ghi trong tháng (1–31) *'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1 || n > 31) {
                      return 'Nhập ngày từ 1 đến 31';
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Danh mục'),
                  items: expenseCategories
                      .map((c) =>
                          DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Ghi chú'),
                  maxLines: 2,
                ),
                SwitchListTile(
                  title: const Text('Đang áp dụng'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Lưu'),
        ),
      ],
    );
  }
}
