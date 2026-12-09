class ReportCard {
  const ReportCard({
    required this.studentId,
    required this.title,
    required this.filePath,
  });

  final int studentId;
  final String title;
  final String filePath;

  String get fileName => filePath.split('/').last;

  factory ReportCard.fromMap(Map<String, dynamic> data) {
    final rawStudentId = data['student_id'];
    final studentId = rawStudentId is int
        ? rawStudentId
        : int.tryParse(rawStudentId?.toString() ?? '');
    final title = data['title']?.toString();
    final filePath = data['file_path']?.toString();

    if (studentId == null ||
        title == null ||
        title.isEmpty ||
        filePath == null ||
        filePath.isEmpty) {
      throw const FormatException('Invalid report card record.');
    }

    return ReportCard(studentId: studentId, title: title, filePath: filePath);
  }
}
