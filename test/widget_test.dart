import 'package:flutter_test/flutter_test.dart';
import 'package:quanly_con/main.dart';

void main() {
  test('deadline is calculated from task start plus allowed duration', () {
    final task = TaskItem(
      id: 'test_task',
      title: 'Đọc sách',
      date: DateTime(2026, 12, 28),
      time: '19:00',
      durationMinutes: 120,
    );

    expect(task.dateTime, DateTime(2026, 12, 28, 19, 0));
    expect(task.deadlineAt, DateTime(2026, 12, 28, 21, 0));
  });

  test('extension history and revised duration survive JSON round trip', () {
    final task = TaskItem(
      id: 'test_task',
      title: 'Làm bài tập',
      date: DateTime(2026, 12, 28),
      time: '19:00',
      durationMinutes: 150,
      extensionHistory: [
        TaskExtensionRecord(
          minutes: 30,
          extendedAt: DateTime(2026, 12, 28, 20, 50),
          previousDeadline: DateTime(2026, 12, 28, 21, 0),
          newDeadline: DateTime(2026, 12, 28, 21, 30),
        ),
      ],
    );

    final restored = TaskItem.fromJson(task.toJson());

    expect(restored.durationMinutes, 150);
    expect(restored.deadlineAt, DateTime(2026, 12, 28, 21, 30));
    expect(restored.extensionHistory, hasLength(1));
    expect(restored.extensionHistory.single.minutes, 30);
    expect(
      restored.extensionHistory.single.newDeadline,
      DateTime(2026, 12, 28, 21, 30),
    );
  });

  test('legacy tasks without duration migrate with a 2-hour default', () {
    final task = TaskItem.fromJson({
      'id': 'legacy_task',
      'title': 'Nhiệm vụ cũ',
      'date': '2026-12-28T00:00:00.000',
      'time': '19:00',
      'done': false,
    });

    expect(task.durationMinutes, 120);
    expect(task.deadlineAt, DateTime(2026, 12, 28, 21, 0));
  });

  test('completion workflow survives JSON round trip', () {
    final submittedAt = DateTime(2026, 12, 28, 8, 45);
    final task = TaskItem(
      id: 'approval_task',
      title: 'Học bài',
      date: DateTime(2026, 12, 28),
      time: '07:00',
      durationMinutes: 120,
      completionStatus: 'awaitingApproval',
      submittedAt: submittedAt,
      overdueReminderIntervalMinutes: 30,
      overdueReminderLimit: 5,
      overdueVoiceMessage: 'Con hãy hoàn thành {task}, {child} nhé!',
    );

    final restored = TaskItem.fromJson(task.toJson());
    expect(restored.awaitingApproval, isTrue);
    expect(restored.done, isFalse);
    expect(restored.submittedAt, submittedAt);
    expect(restored.overdueReminderIntervalMinutes, 30);
    expect(restored.overdueReminderLimit, 5);
    expect(restored.overdueVoiceMessage, 'Con hãy hoàn thành {task}, {child} nhé!');
  });

  test('task phase is derived without marking an expired task completed', () {
    final task = TaskItem(
      id: 'phase_task',
      title: 'Đọc sách',
      date: DateTime(2026, 12, 28),
      time: '07:00',
      durationMinutes: 120,
    );

    expect(task.phaseAt(DateTime(2026, 12, 28, 6, 50)), 'Sắp tới');
    expect(task.phaseAt(DateTime(2026, 12, 28, 8, 0)), 'Đang thực hiện');
    expect(task.phaseAt(DateTime(2026, 12, 28, 9, 0)), 'Quá hạn');
    expect(task.phaseAt(DateTime(2026, 12, 28, 9, 1)), 'Quá hạn');
    expect(task.done, isFalse);
  });
}
