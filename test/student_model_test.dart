import 'package:flutter_test/flutter_test.dart';
import 'package:hism_management_system/models/student.dart';

void main() {
  group('Student parent mapping', () {
    test('retains the original student ID when parsing a database row', () {
      final student = Student.fromMap({
        'id': 42,
        'student_id': 'S-42',
        'name': 'Student',
        'parent_id': 'parent-1',
        'parent_name': 'Parent',
        'year': 'Year 1',
        'photo_url': '',
      });

      expect(student.databaseId, 42);
      expect(student.originalStudentId, 'S-42');
    });

    test('reads parent ID and display name from nested parent data', () {
      final student = Student.fromMap({
        'student_id': 'S-1',
        'parent_id': 'parent-1',
        'parent': {
          'id': 'parent-1',
          'father_name': 'Father',
          'mother_name': 'Mother',
        },
      });

      expect(student.parentId, 'parent-1');
      expect(student.parentName, 'Father / Mother');
    });

    test('supports guardian aliases and nested guardian records', () {
      final student = Student.fromMap({
        'student_id': 'S-2',
        'guardian': {'id': 'guardian-2', 'phone': '555-0100'},
      });

      expect(student.parentId, 'guardian-2');
      expect(student.parentName, '555-0100');
    });

    test('reads a parent ID from guardian ID aliases', () {
      final student = Student.fromMap({
        'student_id': 'S-3',
        'guardianId': 'guardian-3',
        'guardian_name': 'Guardian Name',
      });

      expect(student.parentId, 'guardian-3');
      expect(student.parentName, 'Guardian Name');
    });
  });
}
