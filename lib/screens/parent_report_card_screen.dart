import 'package:flutter/material.dart';
import 'package:hism_management_system/models/report_card.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:hism_management_system/services/parent_report_card_service.dart';
import 'package:pdfrx/pdfrx.dart';

class ParentReportCardScreen extends StatefulWidget {
  const ParentReportCardScreen({super.key});

  @override
  State<ParentReportCardScreen> createState() => _ParentReportCardScreenState();
}

class _ParentReportCardScreenState extends State<ParentReportCardScreen> {
  final _service = ParentReportCardService();

  List<Student> _students = [];
  List<ReportCard> _reportCards = [];
  int? _selectedStudentId;
  String? _childrenError;
  String? _reportCardsError;
  String? _openingFilePath;
  bool _isLoadingChildren = true;
  bool _isLoadingReportCards = false;
  int _reportCardRequest = 0;

  @override
  void initState() {
    super.initState();
    _loadChildren();
  }

  Future<void> _loadChildren() async {
    final selectedStudentId = _selectedStudentId;
    _reportCardRequest++;
    setState(() {
      _isLoadingChildren = true;
      _childrenError = null;
      _reportCardsError = null;
      _reportCards = [];
      _isLoadingReportCards = false;
    });

    try {
      final students = await _service.fetchChildrenForCurrentParent();
      if (!mounted) return;

      final selectedId = students.length == 1
          ? students.single.databaseId
          : students.any((student) => student.databaseId == selectedStudentId)
          ? selectedStudentId
          : null;

      setState(() {
        _students = students;
        _selectedStudentId = selectedId;
        _isLoadingChildren = false;
      });

      if (selectedId != null) {
        await _loadReportCards(selectedId);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _childrenError = error.toString();
        _isLoadingChildren = false;
      });
    }
  }

  Future<void> _loadReportCards(int studentId) async {
    final request = ++_reportCardRequest;
    setState(() {
      _isLoadingReportCards = true;
      _reportCardsError = null;
      _reportCards = [];
    });

    try {
      final reportCards = await _service.fetchReportCards(studentId);
      if (!mounted ||
          request != _reportCardRequest ||
          studentId != _selectedStudentId) {
        return;
      }
      setState(() {
        _reportCards = reportCards;
        _isLoadingReportCards = false;
      });
    } catch (error) {
      if (!mounted ||
          request != _reportCardRequest ||
          studentId != _selectedStudentId) {
        return;
      }
      setState(() {
        _reportCardsError = error.toString();
        _isLoadingReportCards = false;
      });
    }
  }

  void _selectStudent(Student student) {
    final studentId = student.databaseId!;
    if (studentId == _selectedStudentId) return;
    setState(() {
      _selectedStudentId = studentId;
      _reportCards = [];
      _reportCardsError = null;
    });
    _loadReportCards(studentId);
  }

  Future<void> _openReportCard(ReportCard reportCard) async {
    setState(() => _openingFilePath = reportCard.filePath);
    try {
      final signedUrl = await _service.createSignedUrl(reportCard);
      if (!mounted) return;

      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _ReportCardPdfViewer(
            title: reportCard.title,
            signedUrl: signedUrl,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to open report card: $error');
    } finally {
      if (mounted) {
        setState(() => _openingFilePath = null);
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
      appBar: AppBar(title: const Text('My Children’s Report Cards')),
      body: RefreshIndicator(
        onRefresh: _loadChildren,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_isLoadingChildren)
              _buildState(
                const Center(child: CircularProgressIndicator()),
                height: 280,
              )
            else if (_childrenError != null)
              _buildState(
                _buildErrorState(
                  message: 'Unable to load children:\n$_childrenError',
                  onRetry: _loadChildren,
                ),
              )
            else if (_students.isEmpty)
              _buildState(
                _buildInfoState(
                  icon: Icons.school_outlined,
                  message: 'No children are linked to this account.',
                ),
              )
            else ...[
              if (_students.length > 1) _buildChildSelector(context),
              if (_selectedStudentId == null)
                _buildState(
                  _buildInfoState(
                    icon: Icons.touch_app_outlined,
                    message: 'Select a child to view their report cards.',
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                Text(
                  'Report cards',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                ..._buildReportCards(),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChildSelector(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select child',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _students
                  .map(
                    (student) => ChoiceChip(
                      label: Text(
                        '${student.name.isEmpty ? 'Unnamed student' : student.name} '
                        '(${student.studentId})',
                      ),
                      selected: student.databaseId == _selectedStudentId,
                      onSelected: (_) => _selectStudent(student),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildReportCards() {
    if (_isLoadingReportCards) {
      return [
        _buildState(
          const Center(child: CircularProgressIndicator()),
          height: 200,
        ),
      ];
    }

    if (_reportCardsError != null) {
      return [
        _buildState(
          _buildErrorState(
            message: 'Unable to load report cards:\n$_reportCardsError',
            onRetry: () => _loadReportCards(_selectedStudentId!),
          ),
        ),
      ];
    }

    if (_reportCards.isEmpty) {
      return [
        _buildState(
          _buildInfoState(
            icon: Icons.description_outlined,
            message: 'No report cards are available for this child yet.',
          ),
        ),
      ];
    }

    return _reportCards
        .map(
          (reportCard) => Card(
            child: ListTile(
              leading: Icon(
                Icons.picture_as_pdf_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(reportCard.title),
              subtitle: Text(
                reportCard.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: _openingFilePath == null
                  ? () => _openReportCard(reportCard)
                  : null,
              trailing: _openingFilePath == reportCard.filePath
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.chevron_right),
            ),
          ),
        )
        .toList();
  }

  Widget _buildErrorState({
    required String message,
    required VoidCallback onRetry,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildInfoState(icon: Icons.error_outline, message: message),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }

  Widget _buildInfoState({required IconData icon, required String message}) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildState(Widget child, {double height = 220}) {
    return SizedBox(
      height: height,
      child: Center(child: child),
    );
  }
}

class _ReportCardPdfViewer extends StatelessWidget {
  const _ReportCardPdfViewer({required this.title, required this.signedUrl});

  final String title;
  final String signedUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfViewer.uri(
        Uri.parse(signedUrl),
        params: PdfViewerParams(
          backgroundColor: Theme.of(context).colorScheme.surface,
          loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
            final progress = totalBytes == null || totalBytes == 0
                ? null
                : bytesDownloaded / totalBytes;
            return Center(child: CircularProgressIndicator(value: progress));
          },
          errorBannerBuilder: (context, error, stackTrace, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load this PDF:\n$error',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
