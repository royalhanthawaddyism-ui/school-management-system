import 'package:flutter_test/flutter_test.dart';
import 'package:hism_management_system/services/student_service.dart';

void main() {
  group('StudentService photo validation', () {
    test('allows photos up to 1 MB', () {
      expect(StudentService.validatePhotoSize(1024 * 1024), isNull);
      expect(StudentService.validatePhotoSize((1024 * 1024) - 1), isNull);
    });

    test('rejects photos larger than 1 MB', () {
      expect(
        StudentService.validatePhotoSize((1024 * 1024) + 1),
        'Photo must be under 1 MB.',
      );
    });
  });

  group('StudentService parent cleanup decision', () {
    test('marks parent cleanup when no other active students use it', () {
      expect(StudentService.shouldDeleteParent(0), isTrue);
    });

    test('keeps parent active when other active students still use it', () {
      expect(StudentService.shouldDeleteParent(1), isFalse);
    });
  });

  group('StudentService student ID conflicts', () {
    test('ignores the student being updated by database ID', () {
      expect(
        StudentService.hasStudentIdConflict(
          activeStudents: [
            {'id': 12, 'student_id': 'S-2'},
          ],
          excludingDatabaseId: 12,
        ),
        isFalse,
      );
    });

    test('detects a different active student with the requested ID', () {
      expect(
        StudentService.hasStudentIdConflict(
          activeStudents: [
            {'id': 13, 'student_id': 'S-2'},
          ],
          excludingDatabaseId: 12,
        ),
        isTrue,
      );
    });

    test('uses the original student ID when database ID is unavailable', () {
      expect(
        StudentService.hasStudentIdConflict(
          activeStudents: [
            {'id': 12, 'student_id': 'S-2'},
          ],
          excludingStudentId: 'S-2',
        ),
        isFalse,
      );
    });
  });
}
