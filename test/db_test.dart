import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamqorix_academy/db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late AppDb db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = await Directory.systemTemp.createTemp('hamqorix_test');
    db = AppDb()..dbPathOverride = '${tmp.path}/test.db';
    await db.open();
  });

  tearDownAll(() async {
    await db.db.close();
    await tmp.delete(recursive: true);
  });

  test('seed creates demo academy, courses and students', () async {
    final students = await db.list('students');
    final courses = await db.list('courses');
    expect(students.length, greaterThanOrEqualTo(6));
    expect(courses.map((c) => c['name']), contains('Web Development'));
    expect(await db.setting('academy_phone'), '0312-6710516');
  });

  test('admin creation and login; wrong password rejected', () async {
    expect(await db.hasAnyUser(), isFalse);
    await db.createUser(
      name: 'Test Admin',
      username: 'admin',
      password: 'password123',
      role: 'Academy Admin',
    );
    expect(await db.hasAnyUser(), isTrue);
    expect(await db.login('admin', 'password123'), isNotNull);
    expect(await db.login('admin', 'wrong-password'), isNull);
  });

  test(
    'payment transaction creates unique receipts and updates balance',
    () async {
      final invs = await db.invoicesWithBalance();
      final pending = invs.firstWhere((i) => (i['balance'] as double) > 0);
      final r1 = await db.recordPayment(
        invoiceId: pending['id'] as int,
        studentId: pending['student_id'] as int,
        amount: 1000,
        receivedBy: 'test',
      );
      final r2 = await db.recordPayment(
        invoiceId: pending['id'] as int,
        studentId: pending['student_id'] as int,
        amount: 500,
        receivedBy: 'test',
      );
      expect(r1, isNot(r2));
      expect(r1, startsWith('HAMQ-'));
      final after = (await db.invoicesWithBalance()).firstWhere(
        (i) => i['id'] == pending['id'],
      );
      expect(after['paid'], (pending['paid'] as double) + 1500);
    },
  );

  test('invalid payment amount is rejected', () async {
    final invs = await db.invoicesWithBalance();
    expect(
      () => db.recordPayment(
        invoiceId: invs.first['id'] as int,
        studentId: invs.first['student_id'] as int,
        amount: 0,
      ),
      throwsArgumentError,
    );
  });

  test('attendance save persists', () async {
    final students = await db.list('students');
    final ids = students.take(4).map((s) => s['id'] as int).toList();
    await db.saveAttendance(
      personType: 'student',
      date: '2026-12-20',
      statuses: {
        ids[0]: 'Present',
        ids[1]: 'Present',
        ids[2]: 'Late',
        ids[3]: 'Absent',
      },
    );
    final rows = await db.db.query(
      'attendance',
      where: "date='2026-12-20' AND person_type='student'",
    );
    expect(rows.length, 4);
  });

  test('timetable conflict detection against seeded slot', () async {
    final slots = await db.list('timetable');
    final first = slots.first;
    final conflicts = await db.timetableConflicts({
      'day': first['day'],
      'start_time': first['start_time'],
      'end_time': first['end_time'],
      'teacher_id': first['teacher_id'],
      'batch_id': null,
      'classroom': '',
    });
    expect(conflicts, isNotEmpty);
  });

  test('backup export verifies; tampered backup is rejected', () async {
    final backup = await db.exportBackup();
    expect(db.verifyBackup(backup)['students'], greaterThan(0));
    final tampered = backup.replaceFirst('Demo Student', 'Hacked Student');
    expect(() => db.verifyBackup(tampered), throwsFormatException);
  });

  test('backup restore round-trip keeps data', () async {
    final backup = await db.exportBackup();
    final before = (await db.list('students')).length;
    await db.restoreBackup(backup);
    expect((await db.list('students')).length, before);
    expect(await db.login('admin', 'password123'), isNotNull);
  });

  test('dashboard aggregates are consistent', () async {
    final d = await db.dashboard();
    expect(d['total_students'], greaterThan(0));
    expect(
      (d['active_students'] as int) + (d['inactive_students'] as int),
      d['total_students'],
    );
    expect(d['pending_fees'], isA<double>());
  });
}
