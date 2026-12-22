import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'config.dart';
import 'db.dart';
import 'logic.dart';
import 'pdf_service.dart';
import 'screens.dart';
import 'state.dart';

Future<void> shareTextFile(String filename, String content) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsString(content);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path)], text: filename),
  );
}

String toCsv(List<String> headers, List<List<String>> rows) {
  String esc(String v) => '"${v.replaceAll('"', '""')}"';
  return [
    headers.map(esc).join(','),
    ...rows.map((r) => r.map(esc).join(',')),
  ].join('\n');
}

// ---------------------------------------------------------------- attendance
class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({super.key});
  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  String _personType = 'student';
  String _date = todayStr();
  int? _batchId;
  List<DbRow> _batches = [];
  List<DbRow> _people = [];
  Map<int, String> _statuses = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final db = ref.read(dbProvider);
    _batches = await db.list('batches', orderBy: 'name ASC');
    if (_personType == 'student') {
      _people = _batchId == null
          ? await db.db.query(
              'students',
              where: "status='Active'",
              orderBy: 'name ASC',
            )
          : await db.db.query(
              'students',
              where: "status='Active' AND batch_id=?",
              whereArgs: [_batchId],
              orderBy: 'name ASC',
            );
    } else {
      _people = await db.db.query(
        'teachers',
        where: "status='Active'",
        orderBy: 'name ASC',
      );
    }
    final existing = await db.db.query(
      'attendance',
      where: 'person_type=? AND date=?',
      whereArgs: [_personType, _date],
    );
    _statuses = {
      for (final r in existing) r['person_id'] as int: r['status'].toString(),
    };
    for (final p in _people) {
      _statuses.putIfAbsent(p['id'] as int, () => 'Present');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final db = ref.read(dbProvider);
    await db.saveAttendance(
      personType: _personType,
      date: _date,
      statuses: {
        for (final p in _people)
          p['id'] as int: _statuses[p['id']] ?? 'Present',
      },
      batchId: _batchId,
    );
    await db.audit('attendance', '$_personType attendance saved for $_date');
    bumpRefresh(ref);
    if (mounted) showMsg(context, 'Attendance saved for $_date');
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.read(dbProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'student', label: Text('Students')),
                  ButtonSegment(value: 'teacher', label: Text('Teachers')),
                ],
                selected: {_personType},
                onSelectionChanged: (s) {
                  _personType = s.first;
                  _load();
                },
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.parse(_date),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    _date = todayStr(picked);
                    _load();
                  }
                },
                icon: const Icon(Icons.calendar_today),
                label: Text(_date),
              ),
              if (_personType == 'student')
                DropdownButton<int?>(
                  value: _batchId,
                  hint: const Text('All batches'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All batches'),
                    ),
                    ..._batches.map(
                      (b) => DropdownMenuItem<int?>(
                        value: b['id'] as int,
                        child: Text(b['name'].toString()),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    _batchId = v;
                    _load();
                  },
                ),
              OutlinedButton(
                onPressed: () => setState(() {
                  for (final p in _people) {
                    _statuses[p['id'] as int] = 'Present';
                  }
                }),
                child: const Text('Mark All Present'),
              ),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text('Save Attendance'),
              ),
            ],
          ),
        ),
        FutureBuilder(
          future: db.attendanceSummary(_personType, _date.substring(0, 7)),
          builder: (ctx, snap) {
            if (!snap.hasData) return const SizedBox.shrink();
            final s = snap.data as Map<String, Object?>;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'This month: ${s['present']} present/late of '
                  '${s['total']} marked (${s['percent']}%)',
                ),
              ),
            );
          },
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _people.isEmpty
              ? const Center(child: Text('No people found for this filter.'))
              : ListView.builder(
                  itemCount: _people.length,
                  itemBuilder: (ctx, i) {
                    final p = _people[i];
                    final id = p['id'] as int;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p['name'].toString(),
                              style: Theme.of(ctx).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                for (final st in [
                                  'Present',
                                  'Absent',
                                  'Late',
                                  'Leave',
                                ])
                                  ChoiceChip(
                                    label: Text(st),
                                    selected: _statuses[id] == st,
                                    onSelected: (_) =>
                                        setState(() => _statuses[id] = st),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- fees
class FeesPage extends ConsumerStatefulWidget {
  const FeesPage({super.key});
  @override
  ConsumerState<FeesPage> createState() => _FeesPageState();
}

class _FeesPageState extends ConsumerState<FeesPage> {
  String _filter = 'All';

  Future<void> _createInvoice() async {
    final db = ref.read(dbProvider);
    final students = await db.list('students', orderBy: 'name ASC');
    if (!mounted) return;
    if (students.isEmpty) {
      showMsg(context, 'Add a student first.');
      return;
    }
    int? studentId = students.first['id'] as int;
    final title = TextEditingController(text: 'Monthly Fee ${monthStr()}');
    final amount = TextEditingController();
    final discount = TextEditingController(text: '0');
    final scholarship = TextEditingController(text: '0');
    final late = TextEditingController(text: '0');
    final installment = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Fee Invoice'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: studentId,
                decoration: const InputDecoration(labelText: 'Student'),
                items: students
                    .map(
                      (s) => DropdownMenuItem<int>(
                        value: s['id'] as int,
                        child: Text(s['name'].toString()),
                      ),
                    )
                    .toList(),
                onChanged: (v) => studentId = v,
              ),
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              TextField(
                controller: discount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Discount'),
              ),
              TextField(
                controller: scholarship,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Scholarship'),
              ),
              TextField(
                controller: late,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Late Fee'),
              ),
              TextField(
                controller: installment,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Installment No'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final amt = double.tryParse(amount.text) ?? 0;
    if (amt <= 0 || studentId == null) {
      if (mounted) showMsg(context, 'Enter a valid amount.');
      return;
    }
    await db.insertRow('invoices', {
      'student_id': studentId,
      'title': title.text.trim(),
      'month': monthStr(),
      'amount': amt,
      'discount': double.tryParse(discount.text) ?? 0,
      'scholarship': double.tryParse(scholarship.text) ?? 0,
      'late_fee': double.tryParse(late.text) ?? 0,
      'due_date': '${monthStr()}-10',
      'installment_no': int.tryParse(installment.text) ?? 1,
      'created_at': DateTime.now().toIso8601String(),
    });
    bumpRefresh(ref);
    if (mounted) showMsg(context, 'Invoice created.');
  }

  Future<void> _generateMonthly() async {
    final db = ref.read(dbProvider);
    final amountCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate Monthly Invoices'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Creates one invoice for every active student for this '
              'month. Students who already have this month\'s invoice are skipped.',
            ),
            TextField(
              controller: amountCtl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Monthly Amount'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Generate'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final amt = double.tryParse(amountCtl.text) ?? 0;
    if (amt <= 0) {
      if (mounted) showMsg(context, 'Enter a valid amount.');
      return;
    }
    final students = await db.db.query('students', where: "status='Active'");
    var created = 0;
    for (final s in students) {
      final existing = await db.db.query(
        'invoices',
        where: 'student_id=? AND month=? AND title LIKE ?',
        whereArgs: [s['id'], monthStr(), 'Monthly Fee%'],
      );
      if (existing.isNotEmpty) continue;
      await db.insertRow('invoices', {
        'student_id': s['id'],
        'title': 'Monthly Fee ${monthStr()}',
        'month': monthStr(),
        'amount': amt,
        'due_date': '${monthStr()}-10',
        'created_at': DateTime.now().toIso8601String(),
      });
      created++;
    }
    bumpRefresh(ref);
    if (mounted) showMsg(context, 'Created $created invoices.');
  }

  Future<void> _recordPayment(DbRow inv) async {
    final db = ref.read(dbProvider);
    final user = ref.read(sessionProvider);
    final amount = TextEditingController(
      text: (inv['balance'] as double).toStringAsFixed(0),
    );
    var method = 'Cash';
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Record Payment — ${inv['student_name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Net: ${money(inv['net'] as num)}  Paid: ${money(inv['paid'] as num)}  '
                'Balance: ${money(inv['balance'] as num)}',
              ),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount Paid'),
              ),
              DropdownButtonFormField<String>(
                value: method,
                decoration: const InputDecoration(labelText: 'Method'),
                items:
                    ['Cash', 'Bank Transfer', 'JazzCash', 'EasyPaisa', 'Card']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                onChanged: (v) => setLocal(() => method = v ?? 'Cash'),
              ),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Payment'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final amt = double.tryParse(amount.text) ?? 0;
    try {
      final receipt = await db.recordPayment(
        invoiceId: inv['id'] as int,
        studentId: inv['student_id'] as int,
        amount: amt,
        method: method,
        note: note.text.trim(),
        receivedBy: user?['name']?.toString() ?? '',
      );
      bumpRefresh(ref);
      if (!mounted) return;
      final printIt = await confirmDialog(
        context,
        'Payment saved',
        'Receipt: $receipt\n\nPrint/share the receipt now?',
        action: 'Print Receipt',
      );
      if (printIt) {
        final payments = await db.db.query(
          'payments',
          where: 'receipt_no=?',
          whereArgs: [receipt],
        );
        final settings = await db.allSettings();
        final newBalance = feeBalance(
          net: inv['net'] as double,
          paid: (inv['paid'] as double) + amt,
        );
        final bytes = await PdfService.receipt(
          settings: settings,
          payment: payments.first,
          invoice: inv,
          balanceAfter: newBalance,
        );
        await PdfService.printPdf(bytes, 'fee-receipt-$receipt');
      }
    } catch (e) {
      if (mounted) showMsg(context, 'Could not save payment: $e');
    }
  }

  Future<void> _invoiceDetail(DbRow inv) async {
    final db = ref.read(dbProvider);
    final payments = await db.db.query(
      'payments',
      where: 'invoice_id=?',
      whereArgs: [inv['id']],
      orderBy: 'id DESC',
    );
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${inv['student_name']} — ${inv['title']}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text('Amount: ${money(inv['amount'] as num)}'),
              Text('Discount: ${money((inv['discount'] as num?) ?? 0)}'),
              Text('Scholarship: ${money((inv['scholarship'] as num?) ?? 0)}'),
              Text('Late fee: ${money((inv['late_fee'] as num?) ?? 0)}'),
              Text(
                'Net payable: ${money(inv['net'] as num)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Paid: ${money(inv['paid'] as num)}'),
              Text(
                'Balance: ${money(inv['balance'] as num)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if ((inv['advance'] as double) > 0)
                Text('Advance: ${money(inv['advance'] as num)}'),
              Text('Status: ${inv['status_calc']}'),
              const SizedBox(height: 12),
              const Text(
                'Payment History',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (payments.isEmpty) const Text('No payments yet.'),
              ...payments.map(
                (pay) => ListTile(
                  dense: true,
                  title: Text(
                    '${money(pay['amount'] as num)} • ${pay['method']}',
                  ),
                  subtitle: Text('${pay['receipt_no']} • ${pay['paid_date']}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.print),
                    tooltip: 'Print receipt',
                    onPressed: () async {
                      final settings = await db.allSettings();
                      final bytes = await PdfService.receipt(
                        settings: settings,
                        payment: pay,
                        invoice: inv,
                        balanceAfter: inv['balance'] as double,
                      );
                      await PdfService.printPdf(
                        bytes,
                        'fee-receipt-${pay['receipt_no']}',
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _recordPayment(inv);
                    },
                    icon: const Icon(Icons.payments),
                    label: const Text('Record Payment'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final settings = await db.allSettings();
                      final bytes = await PdfService.report(
                        settings: settings,
                        title:
                            'Fee Statement — ${inv['student_name']} (${inv['title']})',
                        headers: ['Receipt', 'Date', 'Amount', 'Method'],
                        rows: payments
                            .map(
                              (pay) => [
                                pay['receipt_no'].toString(),
                                pay['paid_date'].toString(),
                                (pay['amount'] as num).toStringAsFixed(0),
                                pay['method'].toString(),
                              ],
                            )
                            .toList(),
                      );
                      await PdfService.sharePdf(bytes, 'fee-statement.pdf');
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Share Statement PDF'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(refreshProvider);
    final db = ref.read(dbProvider);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Invoices'),
              Tab(text: 'Payments'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final f in ['All', 'Pending', 'Partial', 'Paid'])
                            ChoiceChip(
                              label: Text(f),
                              selected: _filter == f,
                              onSelected: (_) => setState(() => _filter = f),
                            ),
                          OutlinedButton.icon(
                            onPressed: _generateMonthly,
                            icon: const Icon(Icons.auto_awesome),
                            label: const Text('Monthly Invoices'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: FutureBuilder<List<DbRow>>(
                        future: db.invoicesWithBalance(),
                        builder: (ctx, snap) {
                          if (!snap.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          var rows = snap.data!;
                          if (_filter != 'All') {
                            rows = rows
                                .where((r) => r['status_calc'] == _filter)
                                .toList();
                          }
                          if (rows.isEmpty)
                            return const Center(child: Text('No invoices.'));
                          return ListView.builder(
                            itemCount: rows.length,
                            itemBuilder: (ctx, i) {
                              final r = rows[i];
                              final status = r['status_calc'].toString();
                              return Card(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                child: ListTile(
                                  leading: Icon(
                                    status == 'Paid'
                                        ? Icons.check_circle
                                        : status == 'Partial'
                                        ? Icons.pie_chart
                                        : Icons.pending,
                                    color: status == 'Paid'
                                        ? Colors.green
                                        : status == 'Partial'
                                        ? Colors.orange
                                        : Colors.red,
                                  ),
                                  title: Text(
                                    '${r['student_name']} — ${r['title']}',
                                  ),
                                  subtitle: Text(
                                    'Net ${money(r['net'] as num)} • '
                                    'Paid ${money(r['paid'] as num)} • '
                                    'Balance ${money(r['balance'] as num)} • $status',
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.add_card),
                                    tooltip: 'Record payment',
                                    onPressed: () => _recordPayment(r),
                                  ),
                                  onTap: () => _invoiceDetail(r),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
                FutureBuilder<List<DbRow>>(
                  future: db.db.rawQuery('''
              SELECT p.*, s.name AS student_name FROM payments p
              JOIN students s ON s.id=p.student_id ORDER BY p.id DESC'''),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final rows = snap.data!;
                    if (rows.isEmpty)
                      return const Center(child: Text('No payments yet.'));
                    return ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (ctx, i) {
                        final r = rows[i];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: ListTile(
                            leading: const Icon(Icons.receipt_long),
                            title: Text(
                              '${r['student_name']} — ${money(r['amount'] as num)}',
                            ),
                            subtitle: Text(
                              '${r['receipt_no']} • ${r['paid_date']} • ${r['method']}',
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton.icon(
              onPressed: _createInvoice,
              icon: const Icon(Icons.add),
              label: const Text('Create Invoice'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- marks
class MarksPage extends ConsumerStatefulWidget {
  const MarksPage({super.key});
  @override
  ConsumerState<MarksPage> createState() => _MarksPageState();
}

class _MarksPageState extends ConsumerState<MarksPage> {
  List<DbRow> _exams = [];
  List<DbRow> _subjects = [];
  List<DbRow> _students = [];
  int? _examId;
  int? _subjectId;
  final _controllers = <int, TextEditingController>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final db = ref.read(dbProvider);
    _exams = await db.list('exams', orderBy: 'id DESC');
    _subjects = await db.list('subjects', orderBy: 'name ASC');
    if (_exams.isNotEmpty) _examId = _exams.first['id'] as int;
    if (_subjects.isNotEmpty) _subjectId = _subjects.first['id'] as int;
    await _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() => _loading = true);
    final db = ref.read(dbProvider);
    DbRow? exam;
    for (final e in _exams) {
      if (e['id'] == _examId) exam = e;
    }
    if (exam != null && exam['batch_id'] != null) {
      _students = await db.db.query(
        'students',
        where: 'batch_id=?',
        whereArgs: [exam['batch_id']],
        orderBy: 'name ASC',
      );
    } else {
      _students = await db.db.query(
        'students',
        where: "status='Active'",
        orderBy: 'name ASC',
      );
    }
    _controllers.clear();
    if (_examId != null && _subjectId != null) {
      final marks = await db.db.query(
        'marks',
        where: 'exam_id=? AND subject_id=?',
        whereArgs: [_examId, _subjectId],
      );
      final byStudent = {
        for (final m in marks)
          m['student_id'] as int: (m['obtained'] as num).toStringAsFixed(0),
      };
      for (final s in _students) {
        _controllers[s['id'] as int] = TextEditingController(
          text: byStudent[s['id']] ?? '',
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_examId == null || _subjectId == null) {
      showMsg(context, 'Create an exam and a subject first.');
      return;
    }
    final db = ref.read(dbProvider);
    DbRow? subject;
    for (final s in _subjects) {
      if (s['id'] == _subjectId) subject = s;
    }
    final total = (subject?['total_marks'] as num?)?.toDouble() ?? 100;
    var saved = 0;
    for (final s in _students) {
      final text = _controllers[s['id']]?.text.trim() ?? '';
      if (text.isEmpty) continue;
      final obt = double.tryParse(text);
      if (obt == null || obt < 0 || obt > total) {
        showMsg(
          context,
          'Invalid marks for ${s['name']}: must be 0 to '
          '${total.toStringAsFixed(0)}',
        );
        return;
      }
      await db.db.insert('marks', {
        'exam_id': _examId,
        'student_id': s['id'],
        'subject_id': _subjectId,
        'obtained': obt,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      saved++;
    }
    await db.audit(
      'marks',
      'Saved $saved marks exam=$_examId subject=$_subjectId',
    );
    bumpRefresh(ref);
    if (mounted) showMsg(context, 'Saved marks for $saved students.');
  }

  Future<void> _resultCard(DbRow student) async {
    if (_examId == null) return;
    final db = ref.read(dbProvider);
    final results = await db.resultFor(_examId!, student['id'] as int);
    final settings = await db.allSettings();
    DbRow? exam;
    for (final e in _exams) {
      if (e['id'] == _examId) exam = e;
    }
    if (!mounted) return;
    if (results.isEmpty) {
      showMsg(context, 'No marks entered for ${student['name']} in this exam.');
      return;
    }
    var obt = 0.0, tot = 0.0;
    for (final r in results) {
      obt += (r['obtained'] as num).toDouble();
      tot += (r['total_marks'] as num).toDouble();
    }
    final pct = percentage(obtained: obt, total: tot);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Result — ${student['name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ...results.map(
                (r) => ListTile(
                  dense: true,
                  title: Text(r['subject'].toString()),
                  subtitle: Text(
                    '${(r['obtained'] as num).toStringAsFixed(0)}/'
                    '${(r['total_marks'] as num).toStringAsFixed(0)} • '
                    '${r['percent']}% • Grade ${r['grade']} • '
                    '${(r['pass'] == true) ? 'Pass' : 'Fail'}',
                  ),
                ),
              ),
              const Divider(),
              Text(
                'Total: ${obt.toStringAsFixed(0)}/${tot.toStringAsFixed(0)} • '
                '$pct% • Grade ${gradeFor(pct)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final bytes = await PdfService.resultCard(
                settings: settings,
                examName: exam?['name']?.toString() ?? 'Exam',
                student: student,
                results: results,
              );
              await PdfService.printPdf(bytes, 'result-card');
            },
            icon: const Icon(Icons.print),
            label: const Text('Print Result Card'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_exams.isEmpty || _subjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'First create an Examination and Subjects in '
            '"Exams & Results", then come here to enter marks.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              DropdownButton<int>(
                value: _examId,
                items: _exams
                    .map(
                      (e) => DropdownMenuItem<int>(
                        value: e['id'] as int,
                        child: Text(e['name'].toString()),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  _examId = v;
                  _loadStudents();
                },
              ),
              DropdownButton<int>(
                value: _subjectId,
                items: _subjects
                    .map(
                      (s) => DropdownMenuItem<int>(
                        value: s['id'] as int,
                        child: Text(
                          '${s['name']} (/${(s['total_marks'] as num).toStringAsFixed(0)})',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  _subjectId = v;
                  _loadStudents();
                },
              ),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text('Save Marks'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _students.isEmpty
              ? const Center(child: Text('No students in this batch.'))
              : ListView.builder(
                  itemCount: _students.length,
                  itemBuilder: (ctx, i) {
                    final s = _students[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: ListTile(
                        title: Text(s['name'].toString()),
                        subtitle: Text(s['reg_no']?.toString() ?? ''),
                        trailing: SizedBox(
                          width: 110,
                          child: TextField(
                            controller: _controllers[s['id']],
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Marks',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        onTap: () => _resultCard(s),
                      ),
                    );
                  },
                ),
        ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Tip: tap a student name to see/print the result card.'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- ID cards
class IdCardsPage extends ConsumerWidget {
  const IdCardsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(refreshProvider);
    final db = ref.read(dbProvider);
    return FutureBuilder<List<DbRow>>(
      future: db.db.rawQuery('''
        SELECT s.*, c.name AS course_name, b.name AS batch_name
        FROM students s
        LEFT JOIN courses c ON c.id=s.course_id
        LEFT JOIN batches b ON b.id=s.batch_id
        ORDER BY s.name ASC'''),
      builder: (ctx, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snap.data!;
        if (rows.isEmpty) return const Center(child: Text('No students yet.'));
        return ListView.builder(
          itemCount: rows.length,
          itemBuilder: (ctx, i) {
            final s = rows[i];
            Future<Uint8List> make() async {
              final settings = await db.allSettings();
              return PdfService.idCard(
                settings: settings,
                student: s,
                courseName: s['course_name']?.toString() ?? '',
                batchName: s['batch_name']?.toString() ?? '',
              );
            }

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(initialsOf(s['name'].toString())),
                ),
                title: Text(s['name'].toString()),
                subtitle: Text(
                  '${s['reg_no'] ?? ''} • ${s['course_name'] ?? ''} • ${s['batch_name'] ?? ''}',
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.print),
                      tooltip: 'Print ID card',
                      onPressed: () async =>
                          PdfService.printPdf(await make(), 'student-id-card'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.share),
                      tooltip: 'Share ID card PDF',
                      onPressed: () async => PdfService.sharePdf(
                        await make(),
                        'student-id-card.pdf',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------- reports
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});
  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  String _report = 'students';
  List<String> _headers = [];
  List<List<String>> _rows = [];
  bool _loading = false;

  static const _defs = <String, String>{
    'students': 'Student Report',
    'admissions': 'Admission Report',
    'attendance': 'Attendance Report (this month)',
    'fees': 'Fee Collection Report',
    'dues': 'Pending Dues Report',
    'teachers': 'Teacher Report',
    'courses': 'Course Report',
    'batches': 'Batch Report',
    'results': 'Examination Results Report',
    'finance': 'Financial Summary',
  };

  Future<void> _generate() async {
    setState(() => _loading = true);
    final db = ref.read(dbProvider);
    List<DbRow> q;
    switch (_report) {
      case 'students':
        _headers = ['Name', 'Reg No', 'Phone', 'Course', 'Batch', 'Status'];
        q = await db.db.rawQuery('''
          SELECT s.name, s.reg_no, s.phone, c.name course, b.name batch, s.status
          FROM students s LEFT JOIN courses c ON c.id=s.course_id
          LEFT JOIN batches b ON b.id=s.batch_id ORDER BY s.name''');
        _rows = q
            .map(
              (r) => [
                r['name'].toString(),
                r['reg_no']?.toString() ?? '',
                r['phone']?.toString() ?? '',
                r['course']?.toString() ?? '',
                r['batch']?.toString() ?? '',
                r['status'].toString(),
              ],
            )
            .toList();
        break;
      case 'admissions':
        _headers = ['Applicant', 'Phone', 'Course', 'Fee', 'Status', 'Date'];
        q = await db.db.rawQuery('''
          SELECT a.applicant_name, a.phone, c.name course, a.admission_fee,
                 a.status, a.applied_date
          FROM admissions a LEFT JOIN courses c ON c.id=a.course_id
          ORDER BY a.id DESC''');
        _rows = q
            .map(
              (r) => [
                r['applicant_name'].toString(),
                r['phone']?.toString() ?? '',
                r['course']?.toString() ?? '',
                (r['admission_fee'] as num? ?? 0).toStringAsFixed(0),
                r['status'].toString(),
                r['applied_date']?.toString() ?? '',
              ],
            )
            .toList();
        break;
      case 'attendance':
        _headers = ['Date', 'Type', 'Person', 'Status'];
        q = await db.db.rawQuery(
          '''
          SELECT a.date, a.person_type, a.status,
            COALESCE(s.name, t.name, '') person
          FROM attendance a
          LEFT JOIN students s ON a.person_type='student' AND s.id=a.person_id
          LEFT JOIN teachers t ON a.person_type='teacher' AND t.id=a.person_id
          WHERE substr(a.date,1,7)=? ORDER BY a.date DESC''',
          [monthStr()],
        );
        _rows = q
            .map(
              (r) => [
                r['date'].toString(),
                r['person_type'].toString(),
                r['person'].toString(),
                r['status'].toString(),
              ],
            )
            .toList();
        break;
      case 'fees':
        _headers = ['Receipt', 'Date', 'Student', 'Amount', 'Method'];
        q = await db.db.rawQuery(
          '''
          SELECT p.receipt_no, p.paid_date, s.name student, p.amount, p.method
          FROM payments p JOIN students s ON s.id=p.student_id ORDER BY p.id DESC''',
        );
        _rows = q
            .map(
              (r) => [
                r['receipt_no'].toString(),
                r['paid_date'].toString(),
                r['student'].toString(),
                (r['amount'] as num).toStringAsFixed(0),
                r['method'].toString(),
              ],
            )
            .toList();
        break;
      case 'dues':
        _headers = ['Student', 'Invoice', 'Net', 'Paid', 'Balance', 'Status'];
        final invs = await db.invoicesWithBalance();
        _rows = invs
            .where((i) => (i['balance'] as double) > 0)
            .map(
              (i) => [
                i['student_name'].toString(),
                i['title'].toString(),
                (i['net'] as double).toStringAsFixed(0),
                (i['paid'] as double).toStringAsFixed(0),
                (i['balance'] as double).toStringAsFixed(0),
                i['status_calc'].toString(),
              ],
            )
            .toList();
        break;
      case 'teachers':
        _headers = ['Name', 'Phone', 'Subjects', 'Salary', 'Status'];
        q = await db.list('teachers', orderBy: 'name ASC');
        _rows = q
            .map(
              (r) => [
                r['name'].toString(),
                r['phone']?.toString() ?? '',
                r['subjects']?.toString() ?? '',
                (r['salary'] as num? ?? 0).toStringAsFixed(0),
                r['status'].toString(),
              ],
            )
            .toList();
        break;
      case 'courses':
        _headers = [
          'Course',
          'Department',
          'Duration',
          'Fee',
          'Students',
          'Status',
        ];
        q = await db.db.rawQuery('''
          SELECT c.name, d.name dept, c.duration, c.fee, c.status,
            (SELECT COUNT(*) FROM students s WHERE s.course_id=c.id) students
          FROM courses c LEFT JOIN departments d ON d.id=c.department_id
          ORDER BY c.name''');
        _rows = q
            .map(
              (r) => [
                r['name'].toString(),
                r['dept']?.toString() ?? '',
                r['duration']?.toString() ?? '',
                (r['fee'] as num? ?? 0).toStringAsFixed(0),
                r['students'].toString(),
                r['status'].toString(),
              ],
            )
            .toList();
        break;
      case 'batches':
        _headers = [
          'Batch',
          'Code',
          'Course',
          'Teacher',
          'Timing',
          'Students',
          'Capacity',
        ];
        q = await db.db.rawQuery('''
          SELECT b.name, b.code, c.name course, t.name teacher, b.timing, b.capacity,
                 (SELECT COUNT(*) FROM students s WHERE s.batch_id=b.id) students
          FROM batches b LEFT JOIN courses c ON c.id=b.course_id
          LEFT JOIN teachers t ON t.id=b.teacher_id ORDER BY b.name''');
        _rows = q
            .map(
              (r) => [
                r['name'].toString(),
                r['code']?.toString() ?? '',
                r['course']?.toString() ?? '',
                r['teacher']?.toString() ?? '',
                r['timing']?.toString() ?? '',
                r['students'].toString(),
                r['capacity'].toString(),
              ],
            )
            .toList();
        break;
      case 'results':
        _headers = [
          'Exam',
          'Student',
          'Subject',
          'Obtained',
          'Total',
          'Percent',
          'Grade',
        ];
        q = await db.db.rawQuery('''
          SELECT e.name exam, s.name student, sub.name subject,
                 m.obtained, sub.total_marks
          FROM marks m JOIN exams e ON e.id=m.exam_id
          JOIN students s ON s.id=m.student_id
          JOIN subjects sub ON sub.id=m.subject_id
          ORDER BY e.id DESC, s.name''');
        _rows = q.map((r) {
          final pct = percentage(
            obtained: (r['obtained'] as num).toDouble(),
            total: (r['total_marks'] as num).toDouble(),
          );
          return [
            r['exam'].toString(),
            r['student'].toString(),
            r['subject'].toString(),
            (r['obtained'] as num).toStringAsFixed(0),
            (r['total_marks'] as num).toStringAsFixed(0),
            '$pct%',
            gradeFor(pct),
          ];
        }).toList();
        break;
      case 'finance':
        _headers = ['Item', 'Amount'];
        final d = await db.dashboard();
        final salaries = await db.db.rawQuery(
          "SELECT COALESCE(SUM(amount),0) s FROM salaries WHERE month=? AND status='Paid'",
          [monthStr()],
        );
        final sal = (salaries.first['s'] as num).toDouble();
        _rows = [
          [
            'Fee collection this month',
            (d['month_collection'] as double).toStringAsFixed(0),
          ],
          [
            'Pending fees (all time)',
            (d['pending_fees'] as double).toStringAsFixed(0),
          ],
          ['Salaries paid this month', sal.toStringAsFixed(0)],
          [
            'Net this month (collection - salaries)',
            ((d['month_collection'] as double) - sal).toStringAsFixed(0),
          ],
        ];
        break;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.read(dbProvider);
    Future<void> pdf(bool print) async {
      final settings = await db.allSettings();
      final bytes = await PdfService.report(
        settings: settings,
        title: _defs[_report]!,
        headers: _headers,
        rows: _rows,
      );
      if (print) {
        await PdfService.printPdf(bytes, '$_report-report');
      } else {
        await PdfService.sharePdf(bytes, '$_report-report.pdf');
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              DropdownButton<String>(
                value: _report,
                items: _defs.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (v) {
                  _report = v ?? 'students';
                  _generate();
                },
              ),
              OutlinedButton.icon(
                onPressed: () => shareTextFile(
                  '$_report-report.csv',
                  toCsv(_headers, _rows),
                ),
                icon: const Icon(Icons.table_view),
                label: const Text('Export CSV'),
              ),
              OutlinedButton.icon(
                onPressed: () => pdf(false),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Share PDF'),
              ),
              FilledButton.icon(
                onPressed: () => pdf(true),
                icon: const Icon(Icons.print),
                label: const Text('Print'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _rows.isEmpty
              ? const Center(child: Text('No records for this report.'))
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      columns: _headers
                          .map((h) => DataColumn(label: Text(h)))
                          .toList(),
                      rows: _rows
                          .map(
                            (r) => DataRow(
                              cells: r.map((c) => DataCell(Text(c))).toList(),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- users
class UsersPage extends ConsumerWidget {
  const UsersPage({super.key});

  Future<void> _addUser(BuildContext context, WidgetRef ref) async {
    final db = ref.read(dbProvider);
    final students = await db.list('students', orderBy: 'name ASC');
    final name = TextEditingController();
    final username = TextEditingController();
    final password = TextEditingController();
    var role = 'Teacher';
    int? linkedStudent;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Add User'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                TextField(
                  controller: username,
                  decoration: const InputDecoration(labelText: 'Username'),
                ),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password (min 8 characters)',
                  ),
                ),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: roles
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) => setLocal(() => role = v ?? 'Teacher'),
                ),
                if (role == 'Student')
                  DropdownButtonFormField<int?>(
                    value: linkedStudent,
                    decoration: const InputDecoration(
                      labelText: 'Linked Student',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('— None —'),
                      ),
                      ...students.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s['id'] as int,
                          child: Text(s['name'].toString()),
                        ),
                      ),
                    ],
                    onChanged: (v) => setLocal(() => linkedStudent = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create User'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (name.text.trim().isEmpty ||
        username.text.trim().isEmpty ||
        password.text.length < 8) {
      if (context.mounted) {
        showMsg(context, 'Fill all fields. Password must be 8+ characters.');
      }
      return;
    }
    try {
      await db.createUser(
        name: name.text.trim(),
        username: username.text.trim(),
        password: password.text,
        role: role,
        linkedStudentId: linkedStudent,
      );
      await db.audit('create_user', username.text.trim());
      bumpRefresh(ref);
      if (context.mounted) showMsg(context, 'User created.');
    } catch (e) {
      if (context.mounted) {
        showMsg(context, 'Could not create user (username may already exist).');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(refreshProvider);
    final db = ref.read(dbProvider);
    return Scaffold(
      body: FutureBuilder<List<DbRow>>(
        future: db.list('users', orderBy: 'id ASC'),
        builder: (ctx, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snap.data!;
          return ListView(
            children: [
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Roles and permissions'),
                subtitle: Text(
                  'Admin: everything. Teacher: students, attendance, '
                  'exams, marks. Accountant: fees and reports. Receptionist: '
                  'admissions and students. Student: timetable, exams, '
                  'notifications.',
                ),
              ),
              ...rows.map(
                (u) => Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(initialsOf(u['name'].toString())),
                    ),
                    title: Text(u['name'].toString()),
                    subtitle: Text(
                      '@${u['username']} • ${u['role']} • '
                      '${(u['active'] == 1) ? 'Active' : 'Disabled'}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'toggle') {
                          await db.updateRow('users', u['id'] as int, {
                            'active': u['active'] == 1 ? 0 : 1,
                          });
                          bumpRefresh(ref);
                        } else if (action == 'reset') {
                          final ctl = TextEditingController();
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (dctx) => AlertDialog(
                              title: Text('Reset password — ${u['name']}'),
                              content: TextField(
                                controller: ctl,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'New password (min 8)',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dctx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(dctx, true),
                                  child: const Text('Reset'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true && ctl.text.length >= 8) {
                            final salt = makeSalt();
                            await db.updateRow('users', u['id'] as int, {
                              'salt': salt,
                              'pass_hash': hashPassword(ctl.text, salt),
                            });
                            if (context.mounted) {
                              showMsg(context, 'Password reset.');
                            }
                          } else if (ok == true && context.mounted) {
                            showMsg(context, 'Password must be 8+ characters.');
                          }
                        }
                      },
                      itemBuilder: (ctx) => [
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(
                            u['active'] == 1 ? 'Disable user' : 'Enable user',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'reset',
                          child: Text('Reset password'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addUser(context, ref),
        icon: const Icon(Icons.person_add),
        label: const Text('Add User'),
      ),
    );
  }
}

// ---------------------------------------------------------------- settings
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _controllers = <String, TextEditingController>{};
  Set<String> _modulesOff = {};
  bool _loaded = false;

  static const _fields = <(String, String)>[
    ('academy_name', 'Academy Name'),
    ('academy_short', 'Short Name'),
    ('academy_address', 'Address'),
    ('academy_phone', 'Phone / WhatsApp'),
    ('academy_email', 'Email'),
    ('office_hours', 'Office Hours'),
    ('currency', 'Currency (e.g. PKR)'),
    ('academic_session', 'Academic Session'),
    ('powered_by', 'Attribution'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await ref.read(dbProvider).allSettings();
    for (final f in _fields) {
      _controllers[f.$1] = TextEditingController(text: s[f.$1] ?? '');
    }
    _modulesOff = (s['modules_off'] ?? '')
        .split(',')
        .where((e) => e.isNotEmpty)
        .toSet();
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final db = ref.read(dbProvider);
    for (final f in _fields) {
      await db.setSetting(f.$1, _controllers[f.$1]!.text.trim());
    }
    await db.setSetting('modules_off', _modulesOff.join(','));
    await db.audit('settings', 'Academy settings updated');
    bumpRefresh(ref);
    if (mounted) showMsg(context, 'Settings saved.');
  }

  Future<void> _backup() async {
    final db = ref.read(dbProvider);
    final json = await db.exportBackup();
    final dir = await getTemporaryDirectory();
    final name = 'hamqorix-backup-${todayStr()}.json';
    final file = File('${dir.path}/$name');
    await file.writeAsString(json);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'HAMQORIX Academy backup $name',
      ),
    );
  }

  Future<void> _restore() async {
    final db = ref.read(dbProvider);
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked.isEmpty) return;
    final text = await picked.first.xFile.readAsString();
    Map<String, int> counts;
    try {
      counts = db.verifyBackup(text);
    } catch (e) {
      if (mounted) showMsg(context, 'Invalid backup: $e');
      return;
    }
    if (!mounted) return;
    final summary = counts.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key}: ${e.value}')
        .join('\n');
    final ok = await confirmDialog(
      context,
      'Restore this backup?',
      'Current data on this phone will be REPLACED.\n\nRecords in backup:\n'
          '$summary\n\nYou will need to log in again after restore.',
      action: 'Restore',
    );
    if (!ok) return;
    await db.restoreBackup(text);
    bumpRefresh(ref);
    if (mounted) {
      showMsg(context, 'Backup restored. Please log in again.');
      ref.read(sessionProvider.notifier).state = null;
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final db = ref.read(dbProvider);
    final themeMode = ref.watch(themeModeProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Academy Profile', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Demo profile uses public NFE Academy information. It is '
          'not an official endorsement. Change it to your academy here.',
        ),
        const SizedBox(height: 12),
        for (final f in _fields) ...[
          TextField(
            controller: _controllers[f.$1],
            decoration: InputDecoration(
              labelText: f.$2,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('Save Academy Settings'),
        ),
        const Divider(height: 40),
        Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('System')),
            ButtonSegment(value: ThemeMode.light, label: Text('Light')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
          ],
          selected: {themeMode},
          onSelectionChanged: (s) async {
            ref.read(themeModeProvider.notifier).state = s.first;
            await db.setSetting('theme_mode', s.first.name);
          },
        ),
        const Divider(height: 40),
        Text('Modules', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Turn modules on/off. No reinstall needed. Dashboard, '
          'Users and Settings always stay on.',
        ),
        for (final m in modules.where(
          (m) => !['dashboard', 'users', 'settings'].contains(m.id),
        ))
          SwitchListTile(
            title: Text(m.title),
            value: !_modulesOff.contains(m.id),
            onChanged: (on) => setState(() {
              if (on) {
                _modulesOff.remove(m.id);
              } else {
                _modulesOff.add(m.id);
              }
            }),
          ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('Save Module Settings'),
        ),
        const Divider(height: 40),
        Text('Backup & Restore', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Backup is a JSON file with a checksum. Keep it safe — it '
          'contains academy records. Restore replaces current data after '
          'confirmation.',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: _backup,
              icon: const Icon(Icons.backup),
              label: const Text('Export Backup'),
            ),
            OutlinedButton.icon(
              onPressed: _restore,
              icon: const Icon(Icons.restore),
              label: const Text('Restore Backup'),
            ),
          ],
        ),
        const Divider(height: 40),
        Text('Demo Data', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await confirmDialog(
                  context,
                  'Clear demo data?',
                  'Demo students, courses, fees and other demo records will be '
                      'removed. Your users and academy settings stay.',
                  action: 'Clear Demo',
                );
                if (!ok) return;
                await db.clearBusinessData(demoOnly: true);
                bumpRefresh(ref);
                if (mounted) showMsg(context, 'Demo data cleared.');
              },
              icon: const Icon(Icons.cleaning_services),
              label: const Text('Clear Demo Data'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await confirmDialog(
                  context,
                  'Start fresh?',
                  'ALL academy records (students, fees, attendance, exams…) '
                      'will be deleted. Users and settings stay. Export a backup first!',
                  action: 'Delete All Records',
                );
                if (!ok) return;
                await db.clearBusinessData(demoOnly: false);
                bumpRefresh(ref);
                if (mounted) showMsg(context, 'All records cleared.');
              },
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              label: const Text(
                'Start Fresh',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
        const Divider(height: 40),
        Text('Audit Log', style: Theme.of(context).textTheme.titleLarge),
        FutureBuilder<List<DbRow>>(
          future: db.db.query('audit_logs', orderBy: 'id DESC', limit: 30),
          builder: (ctx, snap) {
            if (!snap.hasData) return const SizedBox.shrink();
            if (snap.data!.isEmpty) return const Text('No activity yet.');
            return Column(
              children: snap.data!
                  .map(
                    (r) => ListTile(
                      dense: true,
                      title: Text('${r['action']} — ${r['details']}'),
                      subtitle: Text(
                        '${r['created_at']} ${r['username'] ?? ''}',
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
        const Divider(height: 40),
        const ListTile(
          leading: Icon(Icons.business),
          title: Text('HAMQORIX Software House'),
          subtitle: Text(
            'Turning Ideas Into Software.\nAcademy Management '
            'System • Offline-first • Version 1.0.0',
          ),
        ),
      ],
    );
  }
}
