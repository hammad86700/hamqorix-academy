import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'logic.dart';

typedef DbRow = Map<String, Object?>;

/// Offline-first relational database (SQLite via sqflite).
/// Drift was preferred in the brief; sqflite is used for build reliability
/// (no code generation) with the same relational schema, foreign keys,
/// indexes, migrations and transactions. See LIMITATIONS.md.
class AppDb {
  Database? _db;
  String? dbPathOverride; // tests
  Database get db => _db!;

  static const tables = [
    'settings',
    'users',
    'departments',
    'courses',
    'batches',
    'teachers',
    'staff',
    'students',
    'admissions',
    'attendance',
    'invoices',
    'payments',
    'exams',
    'subjects',
    'marks',
    'timetable',
    'notifications',
    'leaves',
    'salaries',
    'audit_logs',
  ];

  Future<void> open() async {
    final path =
        dbPathOverride ??
        p.join(await getDatabasesPath(), 'hamqorix_academy.db');
    _db = await openDatabase(
      path,
      version: 2,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        final b = db.batch();
        for (final sql in _schema) {
          b.execute(sql);
        }
        await b.commit(noResult: true);
      },
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute(
            "ALTER TABLE students ADD COLUMN documents TEXT DEFAULT ''",
          );
        }
      },
    );
    await _seedIfNeeded();
  }

  static const _schema = <String>[
    'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)',
    '''CREATE TABLE users(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      username TEXT NOT NULL UNIQUE, salt TEXT NOT NULL, pass_hash TEXT NOT NULL,
      role TEXT NOT NULL, linked_student_id INTEGER, active INTEGER DEFAULT 1,
      created_at TEXT)''',
    '''CREATE TABLE departments(id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE, description TEXT DEFAULT '', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE teachers(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      phone TEXT DEFAULT '', email TEXT DEFAULT '', qualification TEXT DEFAULT '',
      subjects TEXT DEFAULT '', salary REAL DEFAULT 0, status TEXT DEFAULT 'Active',
      joined_date TEXT DEFAULT '', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE staff(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      role_title TEXT DEFAULT '', phone TEXT DEFAULT '', email TEXT DEFAULT '',
      salary REAL DEFAULT 0, status TEXT DEFAULT 'Active', joined_date TEXT DEFAULT '',
      is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE courses(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      department_id INTEGER REFERENCES departments(id), duration TEXT DEFAULT '',
      fee REAL DEFAULT 0, description TEXT DEFAULT '', category TEXT DEFAULT '',
      teacher_id INTEGER REFERENCES teachers(id), status TEXT DEFAULT 'Active',
      is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE batches(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      code TEXT DEFAULT '', course_id INTEGER REFERENCES courses(id),
      teacher_id INTEGER REFERENCES teachers(id), start_date TEXT DEFAULT '',
      end_date TEXT DEFAULT '', timing TEXT DEFAULT '', days TEXT DEFAULT '',
      capacity INTEGER DEFAULT 30, classroom TEXT DEFAULT '',
      status TEXT DEFAULT 'Active', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE students(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      reg_no TEXT UNIQUE, phone TEXT DEFAULT '', email TEXT DEFAULT '',
      guardian_name TEXT DEFAULT '', guardian_phone TEXT DEFAULT '',
      address TEXT DEFAULT '', dob TEXT DEFAULT '', gender TEXT DEFAULT '',
      course_id INTEGER REFERENCES courses(id), batch_id INTEGER REFERENCES batches(id),
      admission_date TEXT DEFAULT '', status TEXT DEFAULT 'Active',
      photo_path TEXT DEFAULT '', documents TEXT DEFAULT '',
      is_demo INTEGER DEFAULT 0, created_at TEXT)''',
    '''CREATE TABLE admissions(id INTEGER PRIMARY KEY AUTOINCREMENT,
      applicant_name TEXT NOT NULL, phone TEXT DEFAULT '', guardian_name TEXT DEFAULT '',
      course_id INTEGER REFERENCES courses(id), batch_id INTEGER REFERENCES batches(id),
      admission_fee REAL DEFAULT 0, documents_verified TEXT DEFAULT 'No',
      status TEXT DEFAULT 'Pending', applied_date TEXT DEFAULT '',
      student_id INTEGER REFERENCES students(id), notes TEXT DEFAULT '',
      is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE attendance(id INTEGER PRIMARY KEY AUTOINCREMENT,
      person_type TEXT NOT NULL, person_id INTEGER NOT NULL, date TEXT NOT NULL,
      status TEXT NOT NULL, batch_id INTEGER REFERENCES batches(id),
      UNIQUE(person_type, person_id, date))''',
    '''CREATE TABLE invoices(id INTEGER PRIMARY KEY AUTOINCREMENT,
      student_id INTEGER NOT NULL REFERENCES students(id), title TEXT NOT NULL,
      month TEXT DEFAULT '', amount REAL NOT NULL DEFAULT 0, discount REAL DEFAULT 0,
      scholarship REAL DEFAULT 0, late_fee REAL DEFAULT 0, due_date TEXT DEFAULT '',
      installment_no INTEGER DEFAULT 1, created_at TEXT, is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE payments(id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_id INTEGER NOT NULL REFERENCES invoices(id),
      student_id INTEGER NOT NULL REFERENCES students(id), amount REAL NOT NULL,
      method TEXT DEFAULT 'Cash', receipt_no TEXT NOT NULL UNIQUE,
      paid_date TEXT NOT NULL, note TEXT DEFAULT '', received_by TEXT DEFAULT '',
      is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE exams(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      batch_id INTEGER REFERENCES batches(id), course_id INTEGER REFERENCES courses(id),
      exam_date TEXT DEFAULT '', status TEXT DEFAULT 'Upcoming', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE subjects(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      course_id INTEGER REFERENCES courses(id), total_marks REAL DEFAULT 100,
      passing_marks REAL DEFAULT 40, teacher_id INTEGER REFERENCES teachers(id),
      is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE marks(id INTEGER PRIMARY KEY AUTOINCREMENT,
      exam_id INTEGER NOT NULL REFERENCES exams(id),
      student_id INTEGER NOT NULL REFERENCES students(id),
      subject_id INTEGER NOT NULL REFERENCES subjects(id),
      obtained REAL NOT NULL DEFAULT 0, UNIQUE(exam_id, student_id, subject_id))''',
    '''CREATE TABLE timetable(id INTEGER PRIMARY KEY AUTOINCREMENT, day TEXT NOT NULL,
      start_time TEXT NOT NULL, end_time TEXT NOT NULL,
      batch_id INTEGER REFERENCES batches(id), course_id INTEGER REFERENCES courses(id),
      teacher_id INTEGER REFERENCES teachers(id), subject TEXT DEFAULT '',
      classroom TEXT DEFAULT '', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE notifications(id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL, message TEXT DEFAULT '', type TEXT DEFAULT 'Announcement',
      audience TEXT DEFAULT 'All', created_at TEXT, is_read INTEGER DEFAULT 0,
      is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE leaves(id INTEGER PRIMARY KEY AUTOINCREMENT,
      person_name TEXT NOT NULL, person_type TEXT DEFAULT 'Teacher',
      from_date TEXT DEFAULT '', to_date TEXT DEFAULT '', reason TEXT DEFAULT '',
      status TEXT DEFAULT 'Pending', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE salaries(id INTEGER PRIMARY KEY AUTOINCREMENT,
      person_name TEXT NOT NULL, person_type TEXT DEFAULT 'Teacher',
      month TEXT DEFAULT '', amount REAL DEFAULT 0, paid_date TEXT DEFAULT '',
      method TEXT DEFAULT 'Cash', status TEXT DEFAULT 'Paid', is_demo INTEGER DEFAULT 0)''',
    '''CREATE TABLE audit_logs(id INTEGER PRIMARY KEY AUTOINCREMENT,
      action TEXT NOT NULL, details TEXT DEFAULT '', username TEXT DEFAULT '',
      created_at TEXT)''',
    'CREATE INDEX idx_students_name ON students(name)',
    'CREATE INDEX idx_students_batch ON students(batch_id)',
    'CREATE INDEX idx_attendance_date ON attendance(date, person_type)',
    'CREATE INDEX idx_payments_student ON payments(student_id)',
    'CREATE INDEX idx_payments_date ON payments(paid_date)',
    'CREATE INDEX idx_invoices_student ON invoices(student_id)',
    'CREATE INDEX idx_marks_exam ON marks(exam_id, student_id)',
    'CREATE INDEX idx_timetable_day ON timetable(day)',
  ];

  Future<void> audit(String action, String details, [String user = '']) async {
    await db.insert('audit_logs', {
      'action': action,
      'details': details,
      'username': user,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<String> setting(String key, [String fallback = '']) async {
    final r = await db.query('settings', where: 'key=?', whereArgs: [key]);
    return r.isEmpty ? fallback : (r.first['value'] ?? fallback).toString();
  }

  Future<void> setSetting(String key, String value) async {
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, String>> allSettings() async {
    final r = await db.query('settings');
    return {
      for (final e in r) e['key'].toString(): (e['value'] ?? '').toString(),
    };
  }

  Future<List<DbRow>> list(
    String table, {
    String? search,
    List<String> searchCols = const ['name'],
    String orderBy = 'id DESC',
  }) async {
    if (search != null && search.trim().isNotEmpty) {
      final where = searchCols.map((c) => '$c LIKE ?').join(' OR ');
      return db.query(
        table,
        where: where,
        whereArgs: List.filled(searchCols.length, '%${search.trim()}%'),
        orderBy: orderBy,
      );
    }
    return db.query(table, orderBy: orderBy);
  }

  Future<int> insertRow(String table, DbRow values) => db.insert(table, values);
  Future<int> updateRow(String table, int id, DbRow values) =>
      db.update(table, values, where: 'id=?', whereArgs: [id]);
  Future<int> deleteRow(String table, int id) =>
      db.delete(table, where: 'id=?', whereArgs: [id]);

  Future<List<DbRow>> lookup(String table, String labelCol) =>
      db.query(table, columns: ['id', labelCol], orderBy: '$labelCol ASC');

  Future<bool> hasAnyUser() async {
    final r = await db.rawQuery('SELECT COUNT(*) c FROM users');
    return (r.first['c'] as int) > 0;
  }

  Future<int> createUser({
    required String name,
    required String username,
    required String password,
    required String role,
    int? linkedStudentId,
  }) async {
    final salt = makeSalt();
    return db.insert('users', {
      'name': name,
      'username': username.trim().toLowerCase(),
      'salt': salt,
      'pass_hash': hashPassword(password, salt),
      'role': role,
      'linked_student_id': linkedStudentId,
      'active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<DbRow?> login(String username, String password) async {
    final r = await db.query(
      'users',
      where: 'username=? AND active=1',
      whereArgs: [username.trim().toLowerCase()],
    );
    if (r.isEmpty) return null;
    final u = r.first;
    if (!verifyPassword(
      password,
      u['salt'].toString(),
      u['pass_hash'].toString(),
    )) {
      return null;
    }
    await audit('login', 'User logged in', u['username'].toString());
    return u;
  }

  /// Records a payment in a transaction with a unique receipt number.
  Future<String> recordPayment({
    required int invoiceId,
    required int studentId,
    required double amount,
    String method = 'Cash',
    String note = '',
    String receivedBy = '',
    DateTime? date,
  }) async {
    if (amount <= 0) throw ArgumentError('Amount must be greater than zero');
    final d = date ?? DateTime.now();
    return db.transaction((txn) async {
      final inv = await txn.query(
        'invoices',
        where: 'id=?',
        whereArgs: [invoiceId],
      );
      if (inv.isEmpty) throw StateError('Invoice not found');
      final seqRows = await txn.rawQuery(
        "SELECT COUNT(*) c FROM payments WHERE receipt_no LIKE ?",
        ['HAMQ-${todayStr(d).replaceAll('-', '')}-%'],
      );
      var seq = (seqRows.first['c'] as int) + 1;
      var receipt = receiptNumber(d, seq);
      while ((await txn.query(
        'payments',
        where: 'receipt_no=?',
        whereArgs: [receipt],
      )).isNotEmpty) {
        seq++;
        receipt = receiptNumber(d, seq);
      }
      await txn.insert('payments', {
        'invoice_id': invoiceId,
        'student_id': studentId,
        'amount': round2(amount),
        'method': method,
        'receipt_no': receipt,
        'paid_date': todayStr(d),
        'note': note,
        'received_by': receivedBy,
      });
      await txn.insert('audit_logs', {
        'action': 'payment',
        'details': 'Receipt $receipt amount $amount invoice $invoiceId',
        'username': receivedBy,
        'created_at': DateTime.now().toIso8601String(),
      });
      return receipt;
    });
  }

  Future<List<DbRow>> invoicesWithBalance() async {
    final invs = await db.rawQuery(
      '''
      SELECT i.*, s.name AS student_name, s.reg_no,
        COALESCE((SELECT SUM(amount) FROM payments p WHERE p.invoice_id=i.id),0) AS paid
      FROM invoices i JOIN students s ON s.id=i.student_id ORDER BY i.id DESC''',
    );
    return invs.map((r) {
      final net = invoiceNet(
        amount: (r['amount'] as num).toDouble(),
        discount: (r['discount'] as num? ?? 0).toDouble(),
        scholarship: (r['scholarship'] as num? ?? 0).toDouble(),
        lateFee: (r['late_fee'] as num? ?? 0).toDouble(),
      );
      final paid = (r['paid'] as num).toDouble();
      return {
        ...r,
        'net': net,
        'paid': paid,
        'balance': feeBalance(net: net, paid: paid),
        'advance': advanceAmount(net: net, paid: paid),
        'status_calc': feeStatus(net: net, paid: paid),
      };
    }).toList();
  }

  Future<Map<String, Object?>> dashboard() async {
    Future<int> count(String sql, [List<Object?> args = const []]) async {
      final r = await db.rawQuery(sql, args);
      return (r.first.values.first as num).toInt();
    }

    Future<double> sum(String sql, [List<Object?> args = const []]) async {
      final r = await db.rawQuery(sql, args);
      return (r.first.values.first as num).toDouble();
    }

    final today = todayStr();
    final month = monthStr();
    final invs = await invoicesWithBalance();
    final monthly = <String, double>{};
    for (var i = 5; i >= 0; i--) {
      final d = DateTime(DateTime.now().year, DateTime.now().month - i, 1);
      final m = monthStr(d);
      monthly[m] = await sum(
        "SELECT COALESCE(SUM(amount),0) FROM payments WHERE substr(paid_date,1,7)=?",
        [m],
      );
    }
    return {
      'total_students': await count('SELECT COUNT(*) FROM students'),
      'active_students': await count(
        "SELECT COUNT(*) FROM students WHERE status='Active'",
      ),
      'inactive_students': await count(
        "SELECT COUNT(*) FROM students WHERE status!='Active'",
      ),
      'teachers': await count('SELECT COUNT(*) FROM teachers'),
      'courses': await count('SELECT COUNT(*) FROM courses'),
      'batches': await count('SELECT COUNT(*) FROM batches'),
      'present_today': await count(
        "SELECT COUNT(*) FROM attendance WHERE date=? AND person_type='student' AND status IN ('Present','Late')",
        [today],
      ),
      'marked_today': await count(
        "SELECT COUNT(*) FROM attendance WHERE date=? AND person_type='student'",
        [today],
      ),
      'month_collection': await sum(
        "SELECT COALESCE(SUM(amount),0) FROM payments WHERE substr(paid_date,1,7)=?",
        [month],
      ),
      'pending_fees': invs.fold<double>(
        0,
        (a, r) => a + (r['balance'] as double),
      ),
      'recent_students': await db.query(
        'students',
        orderBy: 'id DESC',
        limit: 5,
      ),
      'upcoming_exams': await db.query(
        'exams',
        where: "exam_date >= ? AND status != 'Completed'",
        whereArgs: [today],
        orderBy: 'exam_date ASC',
        limit: 5,
      ),
      'monthly_collections': monthly,
      'unread_notifications': await count(
        'SELECT COUNT(*) FROM notifications WHERE is_read=0',
      ),
    };
  }

  Future<void> saveAttendance({
    required String personType,
    required String date,
    required Map<int, String> statuses,
    int? batchId,
  }) async {
    await db.transaction((txn) async {
      for (final e in statuses.entries) {
        await txn.insert('attendance', {
          'person_type': personType,
          'person_id': e.key,
          'date': date,
          'status': e.value,
          'batch_id': batchId,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<Map<String, Object?>> attendanceSummary(
    String personType,
    String month,
  ) async {
    final r = await db.rawQuery(
      '''
      SELECT status, COUNT(*) c FROM attendance
      WHERE person_type=? AND substr(date,1,7)=? GROUP BY status''',
      [personType, month],
    );
    var total = 0, present = 0;
    final byStatus = <String, int>{};
    for (final row in r) {
      final c = (row['c'] as num).toInt();
      byStatus[row['status'].toString()] = c;
      total += c;
      if (row['status'] == 'Present' || row['status'] == 'Late') present += c;
    }
    return {
      'total': total,
      'present': present,
      'percent': attendancePercent(present: present, total: total),
      'by_status': byStatus,
    };
  }

  Future<List<DbRow>> timetableConflicts(DbRow slot, {int? ignoreId}) async {
    final all = await db.query(
      'timetable',
      where: 'day=?',
      whereArgs: [slot['day']],
    );
    return all.where((o) {
      if (ignoreId != null && o['id'] == ignoreId) return false;
      return slotsConflict(
        dayA: slot['day'].toString(),
        startA: slot['start_time'].toString(),
        endA: slot['end_time'].toString(),
        dayB: o['day'].toString(),
        startB: o['start_time'].toString(),
        endB: o['end_time'].toString(),
        sameTeacher:
            slot['teacher_id'] != null && slot['teacher_id'] == o['teacher_id'],
        sameBatch:
            slot['batch_id'] != null && slot['batch_id'] == o['batch_id'],
        sameRoom:
            (slot['classroom'] ?? '').toString().isNotEmpty &&
            slot['classroom'] == o['classroom'],
      );
    }).toList();
  }

  Future<List<DbRow>> resultFor(int examId, int studentId) async {
    final rows = await db.rawQuery(
      '''
      SELECT m.obtained, s.name AS subject, s.total_marks, s.passing_marks
      FROM marks m JOIN subjects s ON s.id=m.subject_id
      WHERE m.exam_id=? AND m.student_id=? ORDER BY s.name''',
      [examId, studentId],
    );
    return rows.map((r) {
      final obt = (r['obtained'] as num).toDouble();
      final tot = (r['total_marks'] as num).toDouble();
      final pct = percentage(obtained: obt, total: tot);
      return {
        ...r,
        'percent': pct,
        'grade': gradeFor(pct),
        'pass': isPass(
          obtained: obt,
          passing: (r['passing_marks'] as num).toDouble(),
        ),
      };
    }).toList();
  }

  Future<String> exportBackup() async {
    final data = <String, Object?>{};
    for (final t in tables) {
      data[t] = await db.query(t);
    }
    final payload = jsonEncode(data);
    return jsonEncode({
      'app': 'HAMQORIX Academy Management',
      'backup_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'checksum': sha256.convert(utf8.encode(payload)).toString(),
      'data': data,
    });
  }

  Map<String, int> verifyBackup(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map || decoded['app'] != 'HAMQORIX Academy Management') {
      throw const FormatException('Not a HAMQORIX backup file');
    }
    final data = decoded['data'];
    if (data is! Map) throw const FormatException('Backup has no data');
    final checksum = sha256.convert(utf8.encode(jsonEncode(data))).toString();
    if (checksum != decoded['checksum']) {
      throw const FormatException(
        'Backup checksum failed. File may be damaged or changed.',
      );
    }
    return {
      for (final t in tables)
        t: (data[t] is List) ? (data[t] as List).length : 0,
    };
  }

  Future<void> restoreBackup(String jsonText) async {
    verifyBackup(jsonText);
    final data = (jsonDecode(jsonText) as Map)['data'] as Map;
    await db.transaction((txn) async {
      await txn.execute('PRAGMA defer_foreign_keys = ON');
      for (final t in tables.reversed) {
        await txn.delete(t);
      }
      for (final t in tables) {
        final rows = data[t];
        if (rows is List) {
          for (final r in rows) {
            if (r is Map) {
              await txn.insert(
                t,
                r.map((k, v) => MapEntry(k.toString(), v)),
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        }
      }
    });
    await audit('restore', 'Backup restored');
  }

  Future<void> clearBusinessData({required bool demoOnly}) async {
    const business = [
      'marks',
      'payments',
      'invoices',
      'attendance',
      'admissions',
      'students',
      'timetable',
      'exams',
      'subjects',
      'batches',
      'courses',
      'teachers',
      'staff',
      'departments',
      'notifications',
      'leaves',
      'salaries',
    ];
    await db.transaction((txn) async {
      await txn.execute('PRAGMA defer_foreign_keys = ON');
      for (final t in business) {
        if (demoOnly) {
          try {
            await txn.delete(t, where: 'is_demo=1');
          } catch (_) {}
        } else {
          await txn.delete(t);
        }
      }
    });
    await setSetting('demo_cleared', '1');
    await audit(
      'clear_data',
      demoOnly ? 'Demo data cleared' : 'All business data cleared',
    );
  }

  Future<void> _seedIfNeeded() async {
    if (await setting('seeded') == '1') return;
    final defaults = {
      'academy_name': 'National Freelancing & E-Commerce Academy (NFE Academy)',
      'academy_short': 'NFE Academy, Rahim Yar Khan',
      'academy_address': '2nd Floor, Abdullah Motors, Bypass Road, Zafar Abad Colony, Rahim Yar Khan',
      'academy_phone': '0312-6710516',
      'academy_email': '',
      'office_hours': '4:00 PM - 7:00 PM',
      'currency': 'PKR',
      'academic_session': '2026-27',
      'powered_by': 'Powered by HAMQORIX',
      'demo_note': 'Demo configuration from public sources. Not an official endorsement. Edit in Settings.',
      'modules_off': '',
      'theme_mode': 'system',
    };
    for (final e in defaults.entries) {
      await setSetting(e.key, e.value);
    }

    await db.transaction((txn) async {
      Future<int> ins(String t, DbRow v) => txn.insert(t, {...v, 'is_demo': 1});
      final deptIT = await ins('departments', {
        'name': 'Computer & IT',
        'description': 'Demo department',
      });
      final deptBiz = await ins('departments', {
        'name': 'Business & eCommerce',
        'description': 'Demo department',
      });
      // Course names from public advertisements. Fees/durations are editable
      // DEMO values, not official prices.
      final courseDefs = <(String, int, String, double, String)>[
        ('Basic Computer', deptIT, '2 months (demo)', 8000, 'Computer'),
        ('Graphic Design', deptIT, '3 months (demo)', 15000, 'Design'),
        ('Web Development', deptIT, '4 months (demo)', 25000, 'Development'),
        ('WordPress', deptIT, '2 months (demo)', 12000, 'Development'),
        ('Shopify', deptBiz, '2 months (demo)', 15000, 'eCommerce'),
        ('App Development', deptIT, '4 months (demo)', 30000, 'Development'),
        ('Digital Marketing', deptBiz, '3 months (demo)', 18000, 'Marketing'),
        ('SEO', deptBiz, '2 months (demo)', 12000, 'Marketing'),
        ('Freelancing', deptBiz, '1 month (demo)', 8000, 'Freelancing'),
        ('AI Tools', deptIT, '1 month (demo)', 10000, 'AI'),
      ];
      final courseIds = <String, int>{};
      for (final c in courseDefs) {
        courseIds[c.$1] = await ins('courses', {
          'name': c.$1,
          'department_id': c.$2,
          'duration': c.$3,
          'fee': c.$4,
          'category': c.$5,
          'description': 'Demo course. Fee/duration are demo values.',
          'status': 'Active',
        });
      }
      final t1 = await ins('teachers', {
        'name': 'Demo Teacher One',
        'phone': '0300-0000001',
        'qualification': 'BS Computer Science (demo)',
        'subjects': 'Web Development',
        'salary': 45000,
        'status': 'Active',
        'joined_date': '2026-01-05',
      });
      final t2 = await ins('teachers', {
        'name': 'Demo Teacher Two',
        'phone': '0300-0000002',
        'qualification': 'MBA (demo)',
        'subjects': 'Digital Marketing',
        'salary': 40000,
        'status': 'Active',
        'joined_date': '2026-02-01',
      });
      await ins('staff', {
        'name': 'Demo Receptionist',
        'role_title': 'Receptionist',
        'phone': '0300-0000003',
        'salary': 30000,
        'status': 'Active',
        'joined_date': '2026-01-10',
      });
      final b1 = await ins('batches', {
        'name': 'Web Dev - Evening A',
        'code': 'WD-A',
        'course_id': courseIds['Web Development'],
        'teacher_id': t1,
        'start_date': '2026-12-01',
        'end_date': '2027-03-31',
        'timing': '4:00 PM - 5:30 PM',
        'days': 'Mon, Wed, Fri',
        'capacity': 25,
        'classroom': 'Lab 1',
        'status': 'Active',
      });
      final b2 = await ins('batches', {
        'name': 'Digital Marketing - Evening B',
        'code': 'DM-B',
        'course_id': courseIds['Digital Marketing'],
        'teacher_id': t2,
        'start_date': '2026-12-01',
        'end_date': '2027-02-28',
        'timing': '5:30 PM - 7:00 PM',
        'days': 'Tue, Thu, Sat',
        'capacity': 25,
        'classroom': 'Room 2',
        'status': 'Active',
      });
      final studentDefs = <(String, String, int, int)>[
        (
          'Demo Student Ayesha',
          'NFE-2026-001',
          courseIds['Web Development']!,
          b1,
        ),
        (
          'Demo Student Bilal',
          'NFE-2026-002',
          courseIds['Web Development']!,
          b1,
        ),
        (
          'Demo Student Fatima',
          'NFE-2026-003',
          courseIds['Digital Marketing']!,
          b2,
        ),
        (
          'Demo Student Hassan',
          'NFE-2026-004',
          courseIds['Digital Marketing']!,
          b2,
        ),
        (
          'Demo Student Mahnoor',
          'NFE-2026-005',
          courseIds['Web Development']!,
          b1,
        ),
        (
          'Demo Student Usman',
          'NFE-2026-006',
          courseIds['Digital Marketing']!,
          b2,
        ),
      ];
      final studentIds = <int>[];
      for (var i = 0; i < studentDefs.length; i++) {
        final s = studentDefs[i];
        studentIds.add(
          await ins('students', {
            'name': s.$1,
            'reg_no': s.$2,
            'phone': '0300-100000${i + 1}',
            'guardian_name': 'Demo Guardian ${i + 1}',
            'guardian_phone': '0300-200000${i + 1}',
            'address': 'Rahim Yar Khan (demo)',
            'course_id': s.$3,
            'batch_id': s.$4,
            'admission_date': '2026-12-01',
            'status': i == 5 ? 'Inactive' : 'Active',
            'created_at': DateTime.now().toIso8601String(),
          }),
        );
      }
      await ins('admissions', {
        'applicant_name': 'Demo Applicant One',
        'phone': '0300-3000001',
        'course_id': courseIds['Shopify'],
        'batch_id': b2,
        'admission_fee': 2000,
        'documents_verified': 'No',
        'status': 'Pending',
        'applied_date': todayStr(),
      });
      final month = monthStr();
      for (var i = 0; i < studentIds.length; i++) {
        final invId = await ins('invoices', {
          'student_id': studentIds[i],
          'title': 'Monthly Fee $month (demo)',
          'month': month,
          'amount': 6000,
          'discount': i == 0 ? 500 : 0,
          'scholarship': i == 2 ? 1000 : 0,
          'late_fee': 0,
          'due_date': '$month-10',
          'installment_no': 1,
          'created_at': DateTime.now().toIso8601String(),
        });
        if (i < 4) {
          await ins('payments', {
            'invoice_id': invId,
            'student_id': studentIds[i],
            'amount': i == 3 ? 3000 : (i == 0 ? 5500 : (i == 2 ? 5000 : 6000)),
            'method': i.isEven ? 'Cash' : 'Bank Transfer',
            'receipt_no': receiptNumber(DateTime.now(), 9000 + i),
            'paid_date': todayStr(),
            'note': 'Demo payment',
            'received_by': 'demo',
          });
        }
      }
      for (var i = 0; i < studentIds.length; i++) {
        await txn.insert('attendance', {
          'person_type': 'student',
          'person_id': studentIds[i],
          'date': todayStr(),
          'status': i == 4 ? 'Absent' : (i == 1 ? 'Late' : 'Present'),
          'batch_id': i.isEven ? b1 : b2,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final examId = await ins('exams', {
        'name': 'Monthly Test - December (demo)',
        'batch_id': b1,
        'course_id': courseIds['Web Development'],
        'exam_date': todayStr(DateTime.now().add(const Duration(days: 7))),
        'status': 'Upcoming',
      });
      final sub1 = await ins('subjects', {
        'name': 'HTML/CSS (demo)',
        'course_id': courseIds['Web Development'],
        'total_marks': 100,
        'passing_marks': 40,
        'teacher_id': t1,
      });
      final sub2 = await ins('subjects', {
        'name': 'JavaScript (demo)',
        'course_id': courseIds['Web Development'],
        'total_marks': 100,
        'passing_marks': 40,
        'teacher_id': t1,
      });
      final demoMarks = [88.0, 72.0, 0.0, 0.0, 65.0, 0.0];
      for (final i in [0, 1, 4]) {
        await txn.insert('marks', {
          'exam_id': examId,
          'student_id': studentIds[i],
          'subject_id': sub1,
          'obtained': demoMarks[i],
        });
        await txn.insert('marks', {
          'exam_id': examId,
          'student_id': studentIds[i],
          'subject_id': sub2,
          'obtained': demoMarks[i] - 6,
        });
      }
      for (final slot in [
        ('Monday', '16:00', '17:30', b1, t1, 'HTML/CSS', 'Lab 1'),
        ('Wednesday', '16:00', '17:30', b1, t1, 'JavaScript', 'Lab 1'),
        (
          'Tuesday',
          '17:30',
          '19:00',
          b2,
          t2,
          'Social Media Marketing',
          'Room 2',
        ),
        ('Thursday', '17:30', '19:00', b2, t2, 'SEO Basics', 'Room 2'),
      ]) {
        await ins('timetable', {
          'day': slot.$1,
          'start_time': slot.$2,
          'end_time': slot.$3,
          'batch_id': slot.$4,
          'teacher_id': slot.$5,
          'subject': slot.$6,
          'classroom': slot.$7,
        });
      }
      await ins('notifications', {
        'title': 'Welcome to Academy Management (demo)',
        'message': 'This is demo data. Edit academy details in Settings, or clear demo data to start fresh.',
        'type': 'Announcement',
        'audience': 'All',
        'created_at': DateTime.now().toIso8601String(),
        'is_read': 0,
      });
      await ins('notifications', {
        'title': 'Fee reminder (demo)',
        'message':
            'Monthly fees are due by the 10th. Please pay at the office.',
        'type': 'Fee Reminder',
        'audience': 'Students',
        'created_at': DateTime.now().toIso8601String(),
        'is_read': 0,
      });
      await ins('leaves', {
        'person_name': 'Demo Teacher Two',
        'person_type': 'Teacher',
        'from_date': todayStr(DateTime.now().add(const Duration(days: 3))),
        'to_date': todayStr(DateTime.now().add(const Duration(days: 3))),
        'reason': 'Personal work (demo)',
        'status': 'Pending',
      });
      await ins('salaries', {
        'person_name': 'Demo Teacher One',
        'person_type': 'Teacher',
        'month': month,
        'amount': 45000,
        'paid_date': '$month-01',
        'method': 'Bank Transfer',
        'status': 'Paid',
      });
    });
    await setSetting('seeded', '1');
  }
}
