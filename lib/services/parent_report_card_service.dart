import 'package:hism_management_system/models/report_card.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ParentReportCardService {
  ParentReportCardService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const bucketName = 'report_cards';
  static const signedUrlExpirySeconds = 120;

  final SupabaseClient _client;

  Future<List<Student>> fetchChildrenForCurrentParent() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw StateError('Please sign in to view report cards.');
    }

    final parent = await _client
        .from('parents')
        .select('id')
        .eq('profile_id', userId)
        .eq('deleted', 0)
        .maybeSingle();
    final parentId = parent?['id']?.toString();
    if (parentId == null || parentId.isEmpty) {
      throw StateError('No parent record is linked to this account.');
    }

    final response = await _client
        .from('students')
        .select('id, student_id, name')
        .eq('parent_id', parentId)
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
        .order('created_at', ascending: false);

    return (response as List)
        .cast<Map<String, dynamic>>()
        .map(ReportCard.fromMap)
        .toList();
  }

  Future<String> createSignedUrl(ReportCard reportCard) async {
    if (!reportCard.filePath.startsWith('${reportCard.studentId}/')) {
      throw const FormatException(
        'Report card file path does not match its student.',
      );
    }

    return _client.storage
        .from(bucketName)
        .createSignedUrl(reportCard.filePath, signedUrlExpirySeconds);
  }
}
