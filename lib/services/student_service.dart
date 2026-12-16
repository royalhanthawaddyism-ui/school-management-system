import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hism_management_system/models/parent.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:hism_management_system/services/parent_service.dart';

class StudentService {
  static const int maxPhotoSizeBytes = 1024 * 1024;

  SupabaseClient get _client => Supabase.instance.client;

  static bool hasStudentIdConflict({
    required List<Map<String, dynamic>> activeStudents,
    int? excludingDatabaseId,
    String? excludingStudentId,
  }) {
    return activeStudents.any((row) {
      if (excludingDatabaseId != null) {
        return row['id']?.toString() != excludingDatabaseId.toString();
      }
      if (excludingStudentId != null) {
        return row['student_id']?.toString() != excludingStudentId;
      }
      return true;
    });
  }

  static bool shouldDeleteParent(int otherActiveStudentCount) {
    return otherActiveStudentCount <= 0;
  }

  Future<List<Student>> fetchStudents({String? parentId}) async {
    var query = _client.from('students').select('*, years(*)').eq('deleted', 0);
    if (parentId != null) {
      if (parentId.isEmpty) {
        return [];
      }
      query = query.eq('parent_id', parentId);
    }

    final response = await query;
    final rows = (response as List).cast<Map<String, dynamic>>();
    final parentIds = rows
        .map((row) => row['parent_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (parentIds.isEmpty) {
      return rows.map(Student.fromMap).toList();
    }

    final parentResponse = await _client
        .from('parents')
        .select('id, father_name, mother_name, phone, address')
        .inFilter('id', parentIds);
    final parents = (parentResponse as List)
        .cast<Map<String, dynamic>>()
        .map(Parent.fromMap)
        .fold<Map<String, Parent>>(
          {},
          (map, parent) => map..[parent.id] = parent,
        );
    return rows.map((row) {
      final parent = parents[row['parent_id']?.toString()];
      return Student.fromMap({
        ...row,
        if (parent != null)
          'parent': {
            'id': parent.id,
            'father_name': parent.fatherName,
            'mother_name': parent.motherName,
            'phone': parent.phone,
            'address': parent.address,
          },
      });
    }).toList();
  }

  Future<List<Map<String, dynamic>>> fetchYears() async {
    final response = await _client
        .from('years')
        .select('id, name')
        .eq('deleted', 0)
        .order('id', ascending: true);
    return (response as List).cast<Map<String, dynamic>>();
  }

  static String? validatePhotoSize(int sizeInBytes) {
    if (sizeInBytes <= maxPhotoSizeBytes) {
      return null;
    }
    return 'Photo must be under 1 MB.';
  }

  Future<String> uploadStudentPhoto({
    required XFile photo,
    required String studentId,
  }) async {
    final photoBytes = await photo.readAsBytes();
    final validationMessage = validatePhotoSize(photoBytes.length);
    if (validationMessage != null) {
      throw ArgumentError(validationMessage);
    }

    // Use the original photo name for storage, but sanitize path separators.
    var fileName = photo.name;
    if (fileName.isEmpty) {
      final extension = photo.name.contains('.')
          ? photo.name.substring(photo.name.lastIndexOf('.'))
          : '.jpg';
      fileName = 'student$extension';
    }
    final safeFileName = fileName.replaceAll(RegExp(r'[\\/]+'), '_');
    final safeStudentId = studentId.replaceAll(RegExp(r'[\\/]+'), '_');
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final storagePath = '$timestamp-$safeStudentId-$safeFileName';

    await _client.storage
        .from('profile-photos')
        .uploadBinary(
          storagePath,
          photoBytes,
          fileOptions: FileOptions(contentType: photo.mimeType ?? 'image/jpeg'),
        );

    return _client.storage.from('profile-photos').getPublicUrl(storagePath);
  }

  Future<void> createStudent(Student student) async {
    await _ensureStudentIdAvailable(student.studentId);
    final parentId = await _resolveParentId(student);
    await _client.from('students').insert({
      'student_id': student.studentId,
      'name': student.name,
      'parent_id': parentId,
      'year_id': student.year.isEmpty ? null : student.year,
      'photo_url': student.photoUrl,
      'dob': student.dob,
      'address': student.address,
      'gender': student.gender.isEmpty ? null : student.gender,
      'deleted': 0,
    });
  }

  Future<void> updateStudent(
    Student student, {
    String? originalStudentId,
  }) async {
    final originalId =
        originalStudentId ?? student.originalStudentId ?? student.studentId;
    await _ensureStudentIdAvailable(
      student.studentId,
      excludingDatabaseId: student.databaseId,
      excludingStudentId: originalId,
    );
    final parentId = await _resolveParentId(student);
    var query = _client.from('students').update({
      'student_id': student.studentId,
      'name': student.name,
      'parent_id': parentId,
      'year_id': student.year.isEmpty ? null : student.year,
      'photo_url': student.photoUrl,
      'dob': student.dob,
      'address': student.address,
      'gender': student.gender.isEmpty ? null : student.gender,
    });
    if (student.databaseId != null) {
      query = query.eq('id', student.databaseId!);
    } else {
      query = query.eq('student_id', originalId);
    }
    final response = await query.eq('deleted', 0).select('id');
    if ((response as List).isEmpty) {
      throw StateError('Student record could not be found.');
    }
  }

  Future<void> _ensureStudentIdAvailable(
    String studentId, {
    int? excludingDatabaseId,
    String? excludingStudentId,
  }) async {
    final response = await _client
        .from('students')
        .select('id, student_id')
        .eq('student_id', studentId)
        .eq('deleted', 0);
    final activeStudents = (response as List).cast<Map<String, dynamic>>();
    if (hasStudentIdConflict(
      activeStudents: activeStudents,
      excludingDatabaseId: excludingDatabaseId,
      excludingStudentId: excludingStudentId,
    )) {
      throw const StudentIdAlreadyExistsException();
    }
  }

  Future<String?> _resolveParentId(Student student) async {
    final parentId = student.parentId?.trim();
    final legacyParentValue = student.parentName.trim();
    final candidate = parentId != null && parentId.isNotEmpty
        ? parentId
        : legacyParentValue;
    if (candidate.isEmpty) return null;

    final parent = await ParentService().fetchParentById(candidate);
    if (parent == null) {
      throw ArgumentError(
        'The selected parent could not be found. Select a parent before saving.',
      );
    }

    return parent.id;
  }

  Future<void> deleteStudent(String studentId) async {
    final studentRow = await _client
        .from('students')
        .select('parent_id')
        .eq('student_id', studentId)
        .maybeSingle();

    final parentId = studentRow?['parent_id']?.toString();

    await _client
        .from('students')
        .update({'deleted': 1})
        .eq('student_id', studentId);

    if (parentId == null || parentId.isEmpty) {
      return;
    }

    final otherActiveStudents = await _client
        .from('students')
        .select('id')
        .eq('parent_id', parentId)
        .eq('deleted', 0)
        .neq('student_id', studentId)
        .limit(1);

    final otherActiveStudentCount = (otherActiveStudents as List).length;
    if (!shouldDeleteParent(otherActiveStudentCount)) {
      return;
    }

    await _client.from('parents').update({'deleted': 1}).eq('id', parentId);

    try {
      final parentRow = await _client
          .from('parents')
          .select('profile_id')
          .eq('id', parentId)
          .maybeSingle();

      final profileId = parentRow?['profile_id']?.toString();
      if (profileId != null && profileId.isNotEmpty) {
        await _client
            .from('profiles')
            .update({'deleted': 1})
            .eq('id', profileId);
      }
    } catch (error) {
      debugPrint(
        'Failed to update related profiles for parent $parentId: $error',
      );
    }
  }
}

class StudentIdAlreadyExistsException implements Exception {
  const StudentIdAlreadyExistsException();

  String get message => 'Student ID already exists. Please use a different ID.';

  @override
  String toString() => message;
}
