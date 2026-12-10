import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:hism_management_system/models/report_card.dart';
import 'package:hism_management_system/screens/report_card_pdf_viewer_screen.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:hism_management_system/services/report_card_service.dart';

class AdminReportCardScreen extends StatefulWidget {
  const AdminReportCardScreen({super.key, required this.role});

  final String role;

  @override
  State<AdminReportCardScreen> createState() => _AdminReportCardScreenState();
}

class _AdminReportCardScreenState extends State<AdminReportCardScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _service = ReportCardService();

  List<Student> _students = [];
  List<ReportCard> _reportCards = [];
  int? _selectedStudentId;
  PlatformFile? _selectedFile;
  String? _studentLoadError;
  String? _reportCardLoadError;
  String? _deletingFilePath;
  bool _isLoadingStudents = true;
  bool _isLoadingReportCards = false;
  bool _isUploading = false;
  int _reportCardLoadRequest = 0;

  bool get _canManageReportCards => widget.role == '1';

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _loadStudents() async {
    setState(() {
      _isLoadingStudents = true;
      _studentLoadError = null;
    });

    try {
      final students = await _service.fetchStudents();
      if (!mounted) return;
      setState(() {
        _students = students;
        _selectedStudentId = null;
        _reportCards = [];
        _isLoadingStudents = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _studentLoadError = error.toString();
        _isLoadingStudents = false;
      });
    }
  }

  Future<void> _loadReportCards(int studentId) async {
    final request = ++_reportCardLoadRequest;
    setState(() {
      _isLoadingReportCards = true;
      _reportCardLoadError = null;
      _reportCards = [];
    });

    try {
      final reportCards = await _service.fetchReportCards(studentId);
      if (!mounted ||
          request != _reportCardLoadRequest ||
          studentId != _selectedStudentId) {
        return;
      }
      setState(() {
        _reportCards = reportCards;
        _isLoadingReportCards = false;
      });
    } catch (error) {
      if (!mounted ||
          request != _reportCardLoadRequest ||
          studentId != _selectedStudentId) {
        return;
      }
      setState(() {
        _reportCardLoadError = error.toString();
        _isLoadingReportCards = false;
      });
    }
  }

  void _selectStudent(int? studentId) {
    if (studentId == null) return;
    setState(() {
      _selectedStudentId = studentId;
      _selectedFile = null;
    });
    _loadReportCards(studentId);
  }

  Future<void> _pickPdf() async {
    if (!_canManageReportCards) return;

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (!mounted || file == null) return;

      if (!ReportCardService.isPdfFileName(file.name)) {
        _showMessage('Please choose a PDF file.');
        return;
      }

      setState(() => _selectedFile = file);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to choose PDF: $error');
    }
  }

  Future<void> _uploadReportCard() async {
    if (!_canManageReportCards) return;
    if (!_formKey.currentState!.validate()) return;

    final studentId = _selectedStudentId;
    final file = _selectedFile;
    if (studentId == null) {
      _showMessage('Please select a student.');
      return;
    }
    if (file == null) {
      _showMessage('Please choose a PDF file.');
      return;
    }

    setState(() => _isUploading = true);
    try {
      final bytes = await file.readAsBytes();
      await _service.uploadReportCard(
        studentId: studentId,
        title: _titleController.text,
        fileName: file.name,
        fileBytes: bytes,
      );

      if (!mounted) return;
      _titleController.clear();
      setState(() => _selectedFile = null);
      await _loadReportCards(studentId);
      if (!mounted) return;
      _showMessage('Report card uploaded successfully.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to upload report card: $error');
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _confirmDelete(ReportCard reportCard) async {
    if (!_canManageReportCards) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete report card?'),
        content: Text('“${reportCard.title}” and its PDF will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _deletingFilePath = reportCard.filePath);
    try {
      await _service.deleteReportCard(reportCard);
      await _loadReportCards(reportCard.studentId);
      if (!mounted) return;
      _showMessage('Report card deleted.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to delete report card: $error');
    } finally {
      if (mounted) {
        setState(() => _deletingFilePath = null);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report Cards')),
      body: SafeArea(child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoadingStudents) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_studentLoadError != null) {
      return _buildMessageState(
        icon: Icons.error_outline,
        message: 'Unable to load students:\n$_studentLoadError',
        actionLabel: 'Retry',
        onAction: _loadStudents,
      );
    }

    if (_students.isEmpty) {
      return _buildMessageState(
        icon: Icons.school_outlined,
        message: 'No students are available.',
        actionLabel: 'Reload',
        onAction: _loadStudents,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_canManageReportCards)
          _buildUploadForm(context)
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _buildStudentSelector(),
            ),
          ),
        const SizedBox(height: 24),
        Text(
          'Uploaded report cards',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        _buildReportCardList(),
      ],
    );
  }

  Widget _buildStudentSelector() {
    return DropdownButtonFormField<int>(
      isExpanded: true,
      initialValue: _selectedStudentId,
      decoration: const InputDecoration(
        labelText: 'Student',
        prefixIcon: Icon(Icons.person_outline),
        border: OutlineInputBorder(),
      ),
      hint: const Text('Select a student'),
      items: _students
          .map(
            (student) => DropdownMenuItem<int>(
              value: student.databaseId!,
              child: Text(
                '${student.name.isEmpty ? 'Unnamed student' : student.name} '
                '(${student.studentId})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: _isUploading || _deletingFilePath != null
          ? null
          : _selectStudent,
    );
  }

  Widget _buildUploadForm(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Upload a report card',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              _buildStudentSelector(),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g., Term 1 Report Card',
                  prefixIcon: Icon(Icons.title),
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter a title.'
                    : null,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isUploading ? null : _pickPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(
                  _selectedFile == null ? 'Choose PDF' : 'Choose another PDF',
                ),
              ),
              if (_selectedFile != null) ...[
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.picture_as_pdf),
                  title: Text(
                    _selectedFile!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove selected PDF',
                    onPressed: _isUploading
                        ? null
                        : () => setState(() => _selectedFile = null),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _isUploading ? null : _uploadReportCard,
                icon: _isUploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file),
                label: Text(_isUploading ? 'Uploading…' : 'Upload report card'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportCardList() {
    final studentId = _selectedStudentId;
    if (studentId == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('Select a student to view report cards.')),
      );
    }

    if (_isLoadingReportCards) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_reportCardLoadError != null) {
      return _buildMessageState(
        icon: Icons.error_outline,
        message: 'Unable to load report cards:\n$_reportCardLoadError',
        actionLabel: 'Retry',
        onAction: () => _loadReportCards(studentId),
      );
    }

    if (_reportCards.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text('No report cards uploaded for this student.'),
        ),
      );
    }

    return Column(
      children: _reportCards
          .map(
            (reportCard) => Card(
              child: ListTile(
                leading: Icon(
                  Icons.picture_as_pdf,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  reportCard.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  reportCard.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: _isUploading || _deletingFilePath != null
                    ? null
                    : () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => ReportCardPdfViewerScreen(
                            reportCard: reportCard,
                          ),
                        ),
                      ),
                trailing: _deletingFilePath == reportCard.filePath
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : _canManageReportCards
                    ? IconButton(
                        tooltip: 'Delete report card',
                        onPressed: _deletingFilePath != null || _isUploading
                            ? null
                            : () => _confirmDelete(reportCard),
                        icon: const Icon(Icons.delete_outline),
                      )
                    : const Icon(Icons.chevron_right),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildMessageState({
    required IconData icon,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
