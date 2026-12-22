import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Pure business logic, unit-testable without UI/database.
double round2(num v) => (v * 100).round() / 100.0;

double invoiceNet({
  required double amount,
  double discount = 0,
  double scholarship = 0,
  double lateFee = 0,
}) => round2(max(0, amount - discount - scholarship) + lateFee);

double feeBalance({required double net, required double paid}) =>
    round2(max(0, net - paid));

double advanceAmount({required double net, required double paid}) =>
    round2(max(0, paid - net));

String feeStatus({required double net, required double paid}) {
  if (net <= 0) return 'Paid';
  if (paid <= 0) return 'Pending';
  if (paid < net) return 'Partial';
  return 'Paid';
}

String receiptNumber(DateTime date, int sequence) {
  final d =
      '${date.year.toString().padLeft(4, '0')}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
  return 'HAMQ-$d-${sequence.toString().padLeft(4, '0')}';
}

double attendancePercent({required int present, required int total}) =>
    total <= 0 ? 0 : round2(present * 100 / total);

double percentage({required double obtained, required double total}) =>
    total <= 0 ? 0 : round2(obtained * 100 / total);

String gradeFor(double pct) {
  if (pct >= 90) return 'A+';
  if (pct >= 80) return 'A';
  if (pct >= 70) return 'B';
  if (pct >= 60) return 'C';
  if (pct >= 50) return 'D';
  if (pct >= 40) return 'E';
  return 'F';
}

bool isPass({required double obtained, required double passing}) =>
    obtained >= passing;

int timeToMinutes(String t) {
  final p = t.trim().split(':');
  if (p.length != 2) return -1;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return -1;
  return h * 60 + m;
}

bool slotsConflict({
  required String dayA,
  required String startA,
  required String endA,
  required String dayB,
  required String startB,
  required String endB,
  required bool sameTeacher,
  required bool sameBatch,
  required bool sameRoom,
}) {
  if (dayA.toLowerCase() != dayB.toLowerCase()) return false;
  if (!sameTeacher && !sameBatch && !sameRoom) return false;
  final a1 = timeToMinutes(startA), a2 = timeToMinutes(endA);
  final b1 = timeToMinutes(startB), b2 = timeToMinutes(endB);
  if ([a1, a2, b1, b2].any((v) => v < 0)) return false;
  return a1 < b2 && b1 < a2;
}

String makeSalt([int length = 16]) {
  final rnd = Random.secure();
  return base64UrlEncode(List<int>.generate(length, (_) => rnd.nextInt(256)));
}

/// Salted, iterated SHA-256. Plain passwords are never stored.
String hashPassword(String password, String salt) {
  var digest = sha256.convert(utf8.encode('$salt:$password'));
  for (var i = 0; i < 4096; i++) {
    digest = sha256.convert(digest.bytes);
  }
  return digest.toString();
}

bool verifyPassword(String password, String salt, String expectedHash) =>
    hashPassword(password, salt) == expectedHash;

const roles = [
  'Academy Admin',
  'Teacher',
  'Accountant',
  'Receptionist',
  'Student',
];

const roleModules = <String, Set<String>>{
  'Teacher': {
    'dashboard',
    'students',
    'courses',
    'batches',
    'attendance',
    'exams',
    'marks',
    'timetable',
    'notifications',
    'reports',
  },
  'Accountant': {
    'dashboard',
    'students',
    'admissions',
    'fees',
    'reports',
    'notifications',
  },
  'Receptionist': {
    'dashboard',
    'students',
    'admissions',
    'courses',
    'batches',
    'attendance',
    'timetable',
    'notifications',
    'idcards',
  },
  'Student': {
    'dashboard',
    'courses',
    'batches',
    'timetable',
    'exams',
    'notifications',
  },
};

bool canAccess(String role, String module) {
  if (role == 'Academy Admin') return true;
  return roleModules[role]?.contains(module) ?? module == 'dashboard';
}

String money(num v, [String currency = 'PKR']) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(0);
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${neg ? '-' : ''}${currency.isEmpty ? '' : '$currency '}$buf';
}

String todayStr([DateTime? d]) {
  final x = d ?? DateTime.now();
  return '${x.year.toString().padLeft(4, '0')}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}

String monthStr([DateTime? d]) => todayStr(d).substring(0, 7);
