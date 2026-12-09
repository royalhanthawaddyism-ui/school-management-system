import 'package:hism_management_system/models/report_card.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hism_management_system/services/report_card_service.dart';

void main() {
  group('Report-card student IDs', () {
    test('keeps the database ID separate from the display student code', () {
      final student = Student.fromMap({
        'id': 8,
        'student_id': 'HISM0008',
        'name': 'Student',
      });

      expect(student.databaseId, 8);
      expect(student.studentId, 'HISM0008');
    });

    test('parses the report-card foreign key as a numeric ID', () {
      final reportCard = ReportCard.fromMap({
        'student_id': 8,
        'title': 'Term 1',
        'file_path': '8/term-1.pdf',
      });

      expect(reportCard.studentId, 8);
    });
  });

  group('ReportCardService storage paths', () {
    final timestamp = DateTime.utc(2025, 1, 1);

    test('places a sanitized PDF under the selected student folder', () {
      final path = ReportCardService.buildStoragePath(
        studentId: 'ST-001',
        fileName: r'C:\Documents\Term 1.PDF',
        timestamp: timestamp,
      );

      expect(path, 'ST-001/1735689600000_Term 1.pdf');
    });

    test('rejects filenames that are not PDFs', () {
      expect(
        () => ReportCardService.buildStoragePath(
          studentId: 'ST-001',
          fileName: 'term-1.docx',
          timestamp: timestamp,
        ),
        throwsFormatException,
      );
    });

    test('rejects student IDs that would create nested storage paths', () {
      expect(
        () => ReportCardService.buildStoragePath(
          studentId: '../ST-001',
          fileName: 'term-1.pdf',
          timestamp: timestamp,
        ),
        throwsArgumentError,
      );
    });
  });
}
