import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hism_management_system/models/report_card.dart';
import 'package:hism_management_system/services/report_card_service.dart';
import 'package:pdfrx/pdfrx.dart';

class ReportCardPdfViewerScreen extends StatefulWidget {
  const ReportCardPdfViewerScreen({super.key, required this.reportCard});

  final ReportCard reportCard;

  @override
  State<ReportCardPdfViewerScreen> createState() =>
      _ReportCardPdfViewerScreenState();
}

class _ReportCardPdfViewerScreenState extends State<ReportCardPdfViewerScreen> {
  final _service = ReportCardService();

  String? _signedUrl;
  String? _loadError;
  bool _isLoading = true;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSignedUrl());
  }

  Future<void> _loadSignedUrl() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _signedUrl = null;
    });

    try {
      final signedUrl = await _service
          .createSignedUrl(widget.reportCard)
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _signedUrl = signedUrl;
        _isLoading = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _loadError =
            'The report card took too long to open. Please check your connection and try again.';
        _isLoading = false;
      });
      _showMessage('Unable to open the report card: request timed out.');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Unable to open this report card. Please check your connection and try again.';
        _isLoading = false;
      });
      _showMessage('Unable to open this report card. Please try again.');
    }
  }

  Future<void> _downloadPdf() async {
    final signedUrl = _signedUrl;
    if (_isDownloading || signedUrl == null) return;
    setState(() => _isDownloading = true);

    try {
      final uri = Uri.parse(signedUrl);
      final data = await NetworkAssetBundle(uri)
          .load(signedUrl)
          .timeout(const Duration(seconds: 10));
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final savedUri = await FilePicker.saveFile(
        fileName: widget.reportCard.fileName,
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (mounted && savedUri != null) {
        _showMessage('Report card downloaded successfully.');
      }
    } on TimeoutException {
      if (mounted) {
        _showMessage(
          'Report card download timed out after 10 seconds. Please check your connection and try again.',
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Unable to save this report card. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildPdfBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Loading report card…'),
          ],
        ),
      );
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loadSignedUrl,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final signedUrl = _signedUrl!;
    return PdfViewer.uri(
      Uri.parse(signedUrl),
      params: PdfViewerParams(
        backgroundColor: Theme.of(context).colorScheme.surface,
        loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
          final progress = totalBytes == null || totalBytes == 0
              ? null
              : bytesDownloaded / totalBytes;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(value: progress),
                const SizedBox(height: 12),
                const Text('Loading report card…'),
              ],
            ),
          );
        },
        errorBannerBuilder: (context, error, stackTrace, _) {
          final errorMessage = error.toString().toLowerCase();
          final isTimeout =
              error is TimeoutException ||
              errorMessage.contains('timeout') ||
              errorMessage.contains('timed out');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isTimeout
                    ? 'The report card PDF timed out while loading. '
                          'Please check your connection and try again.'
                    : 'Unable to load this report card PDF. Please '
                          'check your connection and try again.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        },
      ),
      timeout: const Duration(seconds: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reportCard.title),
        actions: [
          IconButton(
            tooltip: 'Download PDF',
            onPressed: _isDownloading || _signedUrl == null
                ? null
                : _downloadPdf,
            icon: _isDownloading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download),
          ),
        ],
      ),
      body: _buildPdfBody(),
    );
  }
}
