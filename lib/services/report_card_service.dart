import 'dart:typed_data';

import 'package:hism_management_system/models/report_card.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReportCardService {
  ReportCardService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const bucketName = 'report_cards';
  static const signedUrlExpirySeconds = 120;

  final SupabaseClient _client;

  Future<List<Student>> fetchStudents() async {
    final response = await _client
        .from('students')
        .select('id, student_id, name')
        .eq('deleted', 0)
        .order('name');

    final students = (response as List)
        .cast<Map<String, dynamic>>()
        .map(Student.fromMap)
        .toList();

    if (students.any((student) => student.databaseId == null)) {
      throw const FormatException('A student record has no numeric ID.');
    }
    if (students.any((student) => student.studentId.isEmpty)) {
      throw const FormatException('A student record has no student ID.');
    }

    return students;
  }

  Future<List<ReportCard>> fetchReportCards(int studentId) async {
    final response = await _client
        .from('report_cards')
        .select('student_id, title, file_path')
        .eq('student_id', studentId)
        .order('file_path', ascending: false);

    return (response as List)
        .cast<Map<String, dynamic>>()
        .map(ReportCard.fromMap)
        .toList();
  }

  Future<String> createSignedUrl(ReportCard reportCard) async {
    _validateFilePath(reportCard);

    return _client.storage
        .from(bucketName)
        .createSignedUrl(reportCard.filePath, signedUrlExpirySeconds);
  }

  Future<void> uploadReportCard({
    required int studentId,
    required String title,
    required String fileName,
    required Uint8List fileBytes,
    DateTime? timestamp,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Title cannot be empty.');
    }
    if (fileBytes.isEmpty) {
      throw ArgumentError.value(
        fileBytes,
        'fileBytes',
        'File cannot be empty.',
      );
    }

    final filePath = buildStoragePath(
      studentId: studentId.toString(),
      fileName: fileName,
      timestamp: timestamp ?? DateTime.now(),
    );

    await _client.storage
        .from(bucketName)
        .uploadBinary(
          filePath,
          fileBytes,
          fileOptions: FileOptions(contentType: 'application/pdf'),
        );

    try {
      await _client.from('report_cards').insert({
        'student_id': studentId,
        'title': normalizedTitle,
        'file_path': filePath,
      });
    } catch (error) {
      try {
        await _client.storage.from(bucketName).remove([filePath]);
      } catch (cleanupError) {
        throw StateError(
          'Could not save the report card record ($error), and the uploaded '
          'file could not be removed ($cleanupError).',
        );
      }
      rethrow;
    }
  }

  Future<void> deleteReportCard(ReportCard reportCard) async {
    _validateFilePath(reportCard);

    await _client.storage.from(bucketName).remove([reportCard.filePath]);
    await _client
        .from('report_cards')
        .delete()
        .eq('student_id', reportCard.studentId)
        .eq('file_path', reportCard.filePath);
  }

  void _validateFilePath(ReportCard reportCard) {
    if (!reportCard.filePath.startsWith('${reportCard.studentId}/')) {
      throw const FormatException(
        'Report card file path does not match its student.',
      );
    }
  }

  static String buildStoragePath({
    required String studentId,
    required String fileName,
    required DateTime timestamp,
  }) {
    final normalizedStudentId = studentId.trim();
    if (normalizedStudentId.isEmpty ||
        normalizedStudentId == '.' ||
        normalizedStudentId == '..' ||
        normalizedStudentId.contains('/') ||
        normalizedStudentId.contains(r'\')) {
      throw ArgumentError.value(
        studentId,
        'studentId',
        'Student ID must be a non-empty path segment.',
      );
    }

    return '$normalizedStudentId/'
        '${timestamp.toUtc().millisecondsSinceEpoch}_'
        '${_normalizePdfFileName(fileName)}';
  }

  static bool isPdfFileName(String fileName) {
    return fileName.trim().toLowerCase().endsWith('.pdf');
  }

  static String _normalizePdfFileName(String fileName) {
    if (!isPdfFileName(fileName)) {
      throw const FormatException('Please select a PDF file.');
    }

    final baseName = fileName.replaceAll(r'\', '/').split('/').last.trim();
    var fileStem = baseName.substring(0, baseName.length - 4).trim();
    fileStem = fileStem.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '_');
    if (fileStem.isEmpty) {
      fileStem = 'report_card';
    }

    return '$fileStem.pdf';
  }
}
