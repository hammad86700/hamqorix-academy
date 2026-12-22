import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'config.dart';
import 'db.dart';
import 'logic.dart';
import 'pdf_service.dart';
import 'state.dart';

void showMsg(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String body, {
  String action = 'Yes',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

String initialsOf(String name) => name
    .split(' ')
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => w[0].toUpperCase())
    .join();

// ---------------------------------------------------------------- dashboard
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(refreshProvider);
    final db = ref.read(dbProvider);
    final user = ref.watch(sessionProvider);
    return FutureBuilder(
      future: Future.wait([db.dashboard(), db.allSettings()]),
      builder: (context, snap) {
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final d = snap.data![0];
        final s = snap.data![1] as Map<String, String>;
        final cur = s['currency'] ?? 'PKR';
        final monthly = d['monthly_collections'] as Map<String, double>;
        final maxVal = monthly.values.fold<double>(1, (a, b) => b > a ? b : a);
        final cards = <(String, String, IconData, Color)>[
          (
            'Total Students',
            '${d['total_students']}',
            Icons.school,
            Colors.blue,
          ),
          (
            'Active Students',
            '${d['active_students']}',
            Icons.check_circle,
            Colors.green,
          ),
          (
            'Inactive',
            '${d['inactive_students']}',
            Icons.pause_circle,
            Colors.orange,
          ),
          ('Teachers', '${d['teachers']}', Icons.person, Colors.purple),
          ('Courses', '${d['courses']}', Icons.menu_book, Colors.teal),
          ('Batches', '${d['batches']}', Icons.groups, Colors.indigo),
          (
            'Present Today',
            '${d['present_today']} / ${d['marked_today']}',
            Icons.fact_check,
            Colors.green,
          ),
          (
            'Fees This Month',
            money(d['month_collection'] as num, cur),
            Icons.payments,
            Colors.blue,
          ),
          (
            'Pending Fees',
            money(d['pending_fees'] as num, cur),
            Icons.pending_actions,
            Colors.red,
          ),
          (
            'Notifications',
            '${d['unread_notifications']} unread',
            Icons.notifications,
            Colors.amber,
          ),
        ];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Assalam-o-Alaikum, ${user?['name'] ?? ''}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              s['academy_short'] ?? '',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if ((s['demo_note'] ?? '').isNotEmpty)
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Demo configuration'),
                  subtitle: Text(s['demo_note']!),
                ),
              ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 190,
                mainAxisExtent: 112,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: cards.length,
              itemBuilder: (ctx, i) {
                final c = cards[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(c.$3, color: c.$4),
                        const SizedBox(height: 6),
                        Text(
                          c.$2,
                          style: Theme.of(ctx).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          c.$1,
                          style: Theme.of(ctx).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fee Collection — Last 6 Months',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 140,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: monthly.entries.map((e) {
                          final h = 20 + 100 * (e.value / maxVal);
                          return Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  money(e.value, ''),
                                  style: const TextStyle(fontSize: 9),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  height: h,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  e.key.substring(5),
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Recent Admissions',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ...((d['recent_students'] as List<DbRow>).map(
              (r) => ListTile(
                leading: CircleAvatar(
                  child: Text(initialsOf(r['name'].toString())),
                ),
                title: Text(r['name'].toString()),
                subtitle: Text(
                  '${r['reg_no'] ?? ''} • ${r['status']} • ${r['admission_date'] ?? ''}',
                ),
              ),
            )),
            const SizedBox(height: 8),
            Text(
              'Upcoming Exams',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if ((d['upcoming_exams'] as List).isEmpty)
              const ListTile(title: Text('No upcoming exams')),
            ...((d['upcoming_exams'] as List<DbRow>).map(
              (r) => ListTile(
                leading: const Icon(Icons.assignment),
                title: Text(r['name'].toString()),
                subtitle: Text('${r['exam_date']} • ${r['status']}'),
              ),
            )),
            const SizedBox(height: 16),
            Center(
              child: Text(
                '${s['powered_by'] ?? 'Powered by HAMQORIX'} • Works offline',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- CRUD list
class EntityListPage extends ConsumerStatefulWidget {
  final EntityDef def;
  const EntityListPage({super.key, required this.def});
  @override
  ConsumerState<EntityListPage> createState() => _EntityListPageState();
}

class _EntityListPageState extends ConsumerState<EntityListPage> {
  String _search = '';

  Future<void> _openForm([DbRow? existing]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EntityFormPage(def: widget.def, existing: existing),
      ),
    );
    if (saved == true) bumpRefresh(ref);
  }

  Future<void> _detail(DbRow row) async {
    final db = ref.read(dbProvider);
    final display = <String, String>{};
    for (final f in widget.def.fields) {
      var v = row[f.name]?.toString() ?? '';
      if (f.type == FieldType.fk && row[f.name] != null) {
        final r = await db.db.query(
          f.fkTable!,
          columns: [f.fkLabel!],
          where: 'id=?',
          whereArgs: [row[f.name]],
        );
        if (r.isNotEmpty) v = r.first[f.fkLabel!].toString();
      }
      if (v.isNotEmpty) display[f.label] = v;
    }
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
                row[widget.def.fields.first.name]?.toString() ??
                    widget.def.title,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...display.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 150,
                        child: Text(
                          e.key,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Expanded(child: Text(e.value)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openForm(row);
                    },
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                  ),
                  if (widget.def.table == 'students')
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _studentExtras(row);
                      },
                      icon: const Icon(Icons.badge),
                      label: const Text('ID Card / Statement'),
                    ),
                  if (widget.def.table == 'admissions') ...[
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _approveAdmission(row);
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Approve'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _printAdmission(row);
                      },
                      icon: const Icon(Icons.print),
                      label: const Text('Print Form'),
                    ),
                  ],
                  if (widget.def.table == 'notifications')
                    OutlinedButton.icon(
                      onPressed: () async {
                        await db.updateRow('notifications', row['id'] as int, {
                          'is_read': 1,
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        bumpRefresh(ref);
                      },
                      icon: const Icon(Icons.mark_email_read),
                      label: const Text('Mark Read'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _delete(row);
                    },
                    icon: const Icon(Icons.delete, color: Colors.red),
                    label: const Text(
                      'Delete',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> _fkName(String table, Object? id) async {
    if (id == null) return '';
    final r = await ref
        .read(dbProvider)
        .db
        .query(table, where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? '' : r.first['name'].toString();
  }

  Future<void> _studentExtras(DbRow student) async {
    final db = ref.read(dbProvider);
    final settings = await db.allSettings();
    final invs = (await db.invoicesWithBalance())
        .where((i) => i['student_id'] == student['id'])
        .toList();
    final att = await db.attendanceSummary('student', monthStr());
    final courseName = await _fkName('courses', student['course_id']);
    final batchName = await _fkName('batches', student['batch_id']);
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(student['name'].toString()),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Course: $courseName'),
              Text('Batch: $batchName'),
              Text('Academy attendance this month: ${att['percent']}%'),
              const SizedBox(height: 10),
              const Text(
                'Fee Statement',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (invs.isEmpty) const Text('No invoices yet.'),
              ...invs.map(
                (i) => ListTile(
                  dense: true,
                  title: Text(i['title'].toString()),
                  subtitle: Text(
                    'Net ${money(i['net'] as num)} • Paid ${money(i['paid'] as num)} • Balance ${money(i['balance'] as num)} • ${i['status_calc']}',
                  ),
                ),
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
              final bytes = await PdfService.idCard(
                settings: settings,
                student: student,
                courseName: courseName,
                batchName: batchName,
              );
              await PdfService.printPdf(bytes, 'student-id-card');
            },
            icon: const Icon(Icons.print),
            label: const Text('Print ID Card'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final bytes = await PdfService.idCard(
                settings: settings,
                student: student,
                courseName: courseName,
                batchName: batchName,
              );
              await PdfService.sharePdf(bytes, 'student-id-card.pdf');
            },
            icon: const Icon(Icons.share),
            label: const Text('Share PDF'),
          ),
        ],
      ),
    );
  }

  Future<void> _approveAdmission(DbRow adm) async {
    final db = ref.read(dbProvider);
    if (adm['status'] == 'Approved' && adm['student_id'] != null) {
      showMsg(context, 'Already approved. Student record exists.');
      return;
    }
    final ok = await confirmDialog(
      context,
      'Approve admission?',
      'This will create a student record for ${adm['applicant_name']}.',
      action: 'Approve',
    );
    if (!ok) return;
    final regNo =
        'REG-${DateTime.now().year}-${(adm['id'] as int).toString().padLeft(4, '0')}';
    final studentId = await db.insertRow('students', {
      'name': adm['applicant_name'],
      'reg_no': regNo,
      'phone': adm['phone'],
      'guardian_name': adm['guardian_name'],
      'course_id': adm['course_id'],
      'batch_id': adm['batch_id'],
      'admission_date': todayStr(),
      'status': 'Active',
      'created_at': DateTime.now().toIso8601String(),
    });
    await db.updateRow('admissions', adm['id'] as int, {
      'status': 'Approved',
      'student_id': studentId,
    });
    await db.audit(
      'admission_approved',
      '${adm['applicant_name']} -> student $studentId ($regNo)',
    );
    bumpRefresh(ref);
    if (mounted) showMsg(context, 'Approved. Student created: $regNo');
  }

  Future<void> _printAdmission(DbRow adm) async {
    final db = ref.read(dbProvider);
    final settings = await db.allSettings();
    final bytes = await PdfService.admissionForm(
      settings: settings,
      admission: adm,
      courseName: await _fkName('courses', adm['course_id']),
      batchName: await _fkName('batches', adm['batch_id']),
    );
    await PdfService.printPdf(bytes, 'admission-form');
  }

  Future<void> _delete(DbRow row) async {
    final db = ref.read(dbProvider);
    if (widget.def.table == 'students') {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Archive or delete student?'),
          content: const Text(
            'Archive keeps fee and attendance history '
            '(recommended). Delete removes the record and may fail if '
            'payments exist.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'archive'),
              child: const Text('Archive'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (choice == 'archive') {
        await db.updateRow('students', row['id'] as int, {
          'status': 'Inactive',
        });
        bumpRefresh(ref);
        if (mounted) showMsg(context, 'Student archived (Inactive).');
        return;
      }
      if (choice != 'delete') return;
    } else {
      final ok = await confirmDialog(
        context,
        'Delete record?',
        'This cannot be undone.',
        action: 'Delete',
      );
      if (!ok) return;
    }
    try {
      await db.deleteRow(widget.def.table, row['id'] as int);
      await db.audit('delete', '${widget.def.table} id=${row['id']}');
      bumpRefresh(ref);
      if (mounted) showMsg(context, 'Deleted.');
    } catch (e) {
      if (mounted) {
        showMsg(
          context,
          'Cannot delete: this record is used by other '
          'records. Archive/deactivate it instead.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(refreshProvider);
    final db = ref.read(dbProvider);
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SearchBar(
              hintText: 'Search ${widget.def.title.toLowerCase()}…',
              leading: const Icon(Icons.search),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<DbRow>>(
              future: db.list(
                widget.def.table,
                search: _search,
                searchCols: widget.def.searchCols,
              ),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return Center(
                    child: Text(
                      'No ${widget.def.title.toLowerCase()} yet.\nTap + to add.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (ctx, i) {
                    final r = rows[i];
                    final title =
                        r[widget.def.fields.first.name]?.toString() ?? '';
                    final sub = widget.def.subtitleField.isEmpty
                        ? ''
                        : (r[widget.def.subtitleField]?.toString() ?? '');
                    final photo = r['photo_path']?.toString() ?? '';
                    final hasPhoto =
                        photo.isNotEmpty && File(photo).existsSync();
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundImage: hasPhoto
                              ? FileImage(File(photo))
                              : null,
                          child: hasPhoto ? null : Text(initialsOf(title)),
                        ),
                        title: Text(title),
                        subtitle: sub.isEmpty ? null : Text(sub),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _detail(r),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: Text('Add ${widget.def.title.split(' ').first}'),
      ),
    );
  }
}

// ---------------------------------------------------------------- CRUD form
class EntityFormPage extends ConsumerStatefulWidget {
  final EntityDef def;
  final DbRow? existing;
  const EntityFormPage({super.key, required this.def, this.existing});
  @override
  ConsumerState<EntityFormPage> createState() => _EntityFormPageState();
}

class _EntityFormPageState extends ConsumerState<EntityFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _dropdowns = <String, String?>{};
  final _fks = <String, int?>{};
  final _lookups = <String, List<DbRow>>{};
  String _photoPath = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final f in widget.def.fields) {
      final v = widget.existing?[f.name];
      switch (f.type) {
        case FieldType.dropdown:
          _dropdowns[f.name] = (v != null && f.options.contains(v.toString()))
              ? v.toString()
              : (f.options.isNotEmpty ? f.options.first : null);
          break;
        case FieldType.fk:
          _fks[f.name] = v as int?;
          break;
        case FieldType.photo:
          _photoPath = v?.toString() ?? '';
          break;
        default:
          _controllers[f.name] = TextEditingController(
            text: v?.toString() ?? '',
          );
      }
    }
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    final db = ref.read(dbProvider);
    for (final f in widget.def.fields) {
      if (f.type == FieldType.fk) {
        _lookups[f.name] = await db.lookup(f.fkTable!, f.fkLabel!);
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(FieldDef f) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) _controllers[f.name]!.text = todayStr(picked);
  }

  Future<void> _pickTime(FieldDef f) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      _controllers[f.name]!.text =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _pickPhoto() async {
    final img = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 80,
    );
    if (img != null) setState(() => _photoPath = img.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final db = ref.read(dbProvider);
    final values = <String, Object?>{};
    for (final f in widget.def.fields) {
      switch (f.type) {
        case FieldType.dropdown:
          values[f.name] = _dropdowns[f.name];
          break;
        case FieldType.fk:
          values[f.name] = _fks[f.name];
          break;
        case FieldType.photo:
          values[f.name] = _photoPath;
          break;
        case FieldType.number:
        case FieldType.money:
          values[f.name] =
              double.tryParse(_controllers[f.name]!.text.trim()) ?? 0;
          break;
        default:
          final t = _controllers[f.name]!.text.trim();
          values[f.name] = t.isEmpty && f.name == 'reg_no' ? null : t;
      }
    }
    if (widget.def.table == 'students' && widget.existing == null) {
      values['created_at'] = DateTime.now().toIso8601String();
      values['reg_no'] ??=
          'REG-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    }
    if (widget.def.table == 'notifications' && widget.existing == null) {
      values['created_at'] = DateTime.now().toIso8601String();
      values['is_read'] = 0;
    }
    if (widget.def.table == 'timetable') {
      final conflicts = await db.timetableConflicts(
        values,
        ignoreId: widget.existing?['id'] as int?,
      );
      if (conflicts.isNotEmpty && mounted) {
        setState(() => _saving = false);
        final ok = await confirmDialog(
          context,
          'Schedule conflict',
          'This overlaps with ${conflicts.length} existing class(es) for the '
              'same teacher, batch, or classroom on ${values['day']}. Save anyway?',
          action: 'Save Anyway',
        );
        if (!ok) return;
        setState(() => _saving = true);
      }
    }
    try {
      if (widget.existing == null) {
        await db.insertRow(widget.def.table, values);
      } else {
        await db.updateRow(
          widget.def.table,
          widget.existing!['id'] as int,
          values,
        );
      }
      await db.audit(
        widget.existing == null ? 'create' : 'update',
        '${widget.def.table}: ${values[widget.def.fields.first.name]}',
      );
      if (mounted) {
        showMsg(context, 'Saved.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMsg(context, 'Could not save: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.existing == null ? 'Add' : 'Edit'} ${widget.def.title}',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final f in widget.def.fields) ...[
              _fieldWidget(f),
              const SizedBox(height: 14),
            ],
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldWidget(FieldDef f) {
    switch (f.type) {
      case FieldType.dropdown:
        return DropdownButtonFormField<String>(
          value: _dropdowns[f.name],
          decoration: InputDecoration(
            labelText: f.label,
            border: const OutlineInputBorder(),
          ),
          items: f.options
              .map((o) => DropdownMenuItem(value: o, child: Text(o)))
              .toList(),
          onChanged: (v) => setState(() => _dropdowns[f.name] = v),
        );
      case FieldType.fk:
        final rows = _lookups[f.name] ?? [];
        return DropdownButtonFormField<int?>(
          value: _fks[f.name],
          decoration: InputDecoration(
            labelText: f.label,
            border: const OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('— None —')),
            ...rows.map(
              (r) => DropdownMenuItem<int?>(
                value: r['id'] as int,
                child: Text(r[f.fkLabel!].toString()),
              ),
            ),
          ],
          onChanged: (v) => setState(() => _fks[f.name] = v),
        );
      case FieldType.photo:
        final has = _photoPath.isNotEmpty && File(_photoPath).existsSync();
        return Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundImage: has ? FileImage(File(_photoPath)) : null,
              child: has ? null : const Icon(Icons.person),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _pickPhoto,
              icon: const Icon(Icons.photo_library),
              label: const Text('Choose Photo'),
            ),
          ],
        );
      case FieldType.date:
        return TextFormField(
          controller: _controllers[f.name],
          readOnly: true,
          decoration: InputDecoration(
            labelText: f.label,
            hintText: 'YYYY-MM-DD',
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.calendar_today),
          ),
          onTap: () => _pickDate(f),
        );
      case FieldType.time:
        return TextFormField(
          controller: _controllers[f.name],
          readOnly: true,
          decoration: InputDecoration(
            labelText: f.label,
            hintText: 'HH:mm',
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.access_time),
          ),
          onTap: () => _pickTime(f),
          validator: (v) {
            if (f.required && (v == null || v.isEmpty)) {
              return '${f.label} is required';
            }
            if (v != null && v.isNotEmpty && timeToMinutes(v) < 0) {
              return 'Use HH:mm (24-hour)';
            }
            return null;
          },
        );
      default:
        return TextFormField(
          controller: _controllers[f.name],
          maxLines: f.type == FieldType.multiline ? 3 : 1,
          keyboardType:
              (f.type == FieldType.number || f.type == FieldType.money)
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            labelText: f.label,
            border: const OutlineInputBorder(),
          ),
          validator: (v) {
            if (f.required && (v == null || v.trim().isEmpty)) {
              return '${f.label} is required';
            }
            if ((f.type == FieldType.number || f.type == FieldType.money) &&
                v != null &&
                v.trim().isNotEmpty &&
                double.tryParse(v.trim()) == null) {
              return 'Enter a valid number';
            }
            return null;
          },
        );
    }
  }
}

class TabbedEntitiesPage extends StatelessWidget {
  final List<String> entityKeys;
  const TabbedEntitiesPage({super.key, required this.entityKeys});

  @override
  Widget build(BuildContext context) {
    if (entityKeys.length == 1) {
      return EntityListPage(def: entities[entityKeys.first]!);
    }
    return DefaultTabController(
      length: entityKeys.length,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            tabs: entityKeys.map((k) => Tab(text: entities[k]!.title)).toList(),
          ),
          Expanded(
            child: TabBarView(
              children: entityKeys
                  .map((k) => EntityListPage(def: entities[k]!))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
