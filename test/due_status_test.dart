import 'package:flutter_test/flutter_test.dart';
import 'package:petapp/shared/due_status.dart';

void main() {
  DateTime days(int n) {
    final t = DateTime.now();
    return DateTime(t.year, t.month, t.day).add(Duration(days: n));
  }

  group('dueStatusFor', () {
    test('null date → none', () {
      expect(dueStatusFor(null), DueStatus.none);
    });

    test('a date earlier today is NOT overdue (due soon)', () {
      // Stored at midnight today; opening the app later the same day must not
      // read as overdue.
      final todayMidnight = days(0);
      expect(dueStatusFor(todayMidnight), DueStatus.dueSoon);
    });

    test('yesterday is overdue', () {
      expect(dueStatusFor(days(-1)), DueStatus.overdue);
    });

    test('within the soon window is due soon', () {
      expect(dueStatusFor(days(10)), DueStatus.dueSoon);
    });

    test('beyond the soon window is ok', () {
      expect(dueStatusFor(days(60)), DueStatus.ok);
    });
  });
}
