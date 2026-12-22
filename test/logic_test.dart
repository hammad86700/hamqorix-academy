import 'package:flutter_test/flutter_test.dart';
import 'package:hamqorix_academy/logic.dart';

void main() {
  group('fee calculations', () {
    test('net applies discount, scholarship and late fee', () {
      expect(
        invoiceNet(
          amount: 6000,
          discount: 500,
          scholarship: 1000,
          lateFee: 200,
        ),
        4700,
      );
    });
    test('balance never negative; overpayment is advance', () {
      expect(feeBalance(net: 5000, paid: 3000), 2000);
      expect(feeBalance(net: 5000, paid: 6000), 0);
      expect(advanceAmount(net: 5000, paid: 6000), 1000);
    });
    test('status transitions', () {
      expect(feeStatus(net: 5000, paid: 0), 'Pending');
      expect(feeStatus(net: 5000, paid: 1), 'Partial');
      expect(feeStatus(net: 5000, paid: 5000), 'Paid');
    });
    test('receipt numbers formatted and unique per sequence', () {
      final d = DateTime(2026, 12, 22);
      expect(receiptNumber(d, 7), 'HAMQ-20261222-0007');
      expect(receiptNumber(d, 7) == receiptNumber(d, 8), isFalse);
    });
  });

  group('attendance and grades', () {
    test('attendance percentage', () {
      expect(attendancePercent(present: 18, total: 20), 90);
      expect(attendancePercent(present: 0, total: 0), 0);
    });
    test('grade boundaries', () {
      expect(gradeFor(95), 'A+');
      expect(gradeFor(80), 'A');
      expect(gradeFor(70), 'B');
      expect(gradeFor(60), 'C');
      expect(gradeFor(50), 'D');
      expect(gradeFor(40), 'E');
      expect(gradeFor(39), 'F');
      expect(percentage(obtained: 88, total: 100), 88);
      expect(isPass(obtained: 40, passing: 40), isTrue);
      expect(isPass(obtained: 39, passing: 40), isFalse);
    });
  });

  group('timetable conflicts', () {
    test('same teacher overlapping same day conflicts', () {
      expect(
        slotsConflict(
          dayA: 'Monday',
          startA: '16:00',
          endA: '17:30',
          dayB: 'Monday',
          startB: '17:00',
          endB: '18:00',
          sameTeacher: true,
          sameBatch: false,
          sameRoom: false,
        ),
        isTrue,
      );
    });
    test('back-to-back classes do not conflict', () {
      expect(
        slotsConflict(
          dayA: 'Monday',
          startA: '16:00',
          endA: '17:30',
          dayB: 'Monday',
          startB: '17:30',
          endB: '19:00',
          sameTeacher: true,
          sameBatch: true,
          sameRoom: true,
        ),
        isFalse,
      );
    });
    test('different day or unrelated resources do not conflict', () {
      expect(
        slotsConflict(
          dayA: 'Monday',
          startA: '16:00',
          endA: '17:30',
          dayB: 'Tuesday',
          startB: '16:00',
          endB: '17:30',
          sameTeacher: true,
          sameBatch: false,
          sameRoom: false,
        ),
        isFalse,
      );
      expect(
        slotsConflict(
          dayA: 'Monday',
          startA: '16:00',
          endA: '17:30',
          dayB: 'Monday',
          startB: '16:00',
          endB: '17:30',
          sameTeacher: false,
          sameBatch: false,
          sameRoom: false,
        ),
        isFalse,
      );
    });
  });

  group('password hashing and roles', () {
    test('hash verifies and wrong password fails', () {
      final salt = makeSalt();
      final hash = hashPassword('secret123', salt);
      expect(hash, isNot(contains('secret123')));
      expect(verifyPassword('secret123', salt, hash), isTrue);
      expect(verifyPassword('wrong-password', salt, hash), isFalse);
    });
    test('role permissions', () {
      expect(canAccess('Academy Admin', 'settings'), isTrue);
      expect(canAccess('Teacher', 'marks'), isTrue);
      expect(canAccess('Teacher', 'fees'), isFalse);
      expect(canAccess('Accountant', 'fees'), isTrue);
      expect(canAccess('Student', 'users'), isFalse);
      expect(canAccess('Student', 'timetable'), isTrue);
    });
  });
}
