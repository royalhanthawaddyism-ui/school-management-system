import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:hism_management_system/models/teacher.dart';
import 'package:hism_management_system/screens/teacher_insert_update_screen.dart';
import 'package:hism_management_system/services/teacher_service.dart';

class TeacherDetailScreen extends StatefulWidget {
  const TeacherDetailScreen({
    super.key,
    this.teacher,
    this.teachers,
    this.initialIndex = 0,
    required this.role,
  });

  final Teacher? teacher;
  final List<Teacher>? teachers;
  final int initialIndex;
  final String role;

  @override
  State<TeacherDetailScreen> createState() => _TeacherDetailScreenState();
}

class _TeacherDetailScreenState extends State<TeacherDetailScreen> {
  late List<Teacher> _teachers;
  late int _currentIndex;
  late final PageController _pageController;
  bool _isDeleting = false;
  bool _isSavingImage = false;
  bool _isOperationInProgress = false;
  bool _hasChanges = false;

  final GlobalKey _globalKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _teachers = widget.teachers == null
        ? <Teacher>[if (widget.teacher != null) widget.teacher!]
        : List<Teacher>.from(widget.teachers!);
    _currentIndex = _teachers.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, _teachers.length - 1).toInt();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Teacher get _currentTeacher => _teachers[_currentIndex];

  bool get _isBusy => _isOperationInProgress || _isDeleting || _isSavingImage;

  Future<void> _leaveScreen() async {
    if (!mounted) return;
    Navigator.pop(context, _hasChanges);
  }

  Future<void> _deleteTeacher() async {
    if (_isBusy || _teachers.isEmpty) return;
    final deletedTeacher = _currentTeacher;
    setState(() {
      _isDeleting = true;
      _isOperationInProgress = true;
    });

    try {
      await TeacherService().deleteTeacher(deletedTeacher.employeeId);
      try {
        await TeacherService().deleteTeacherPhoto(deletedTeacher.photoUrl);
      } catch (_) {
        // The soft-delete is complete even if storage cleanup reports an error.
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Teacher deleted successfully.')),
      );

      setState(() {
        _teachers.removeAt(_currentIndex);
        _hasChanges = true;
      });

      if (_teachers.isEmpty) {
        Navigator.pop(context, true);
        return;
      }

      _currentIndex = _currentIndex.clamp(0, _teachers.length - 1).toInt();
      if (!mounted) return;
      setState(() {});
      _pageController.jumpToPage(_currentIndex);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete teacher: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
          _isOperationInProgress = false;
        });
      }
    }
  }

  Future<void> _openEditScreen() async {
    if (_isBusy || _teachers.isEmpty) return;
    setState(() => _isOperationInProgress = true);

    final updatedTeacher = await Navigator.push<Teacher>(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherInsertUpdateScreen(teacher: _currentTeacher),
      ),
    );

    if (!mounted) return;
    setState(() => _isOperationInProgress = false);

    if (updatedTeacher != null) {
      setState(() {
        _teachers[_currentIndex] = updatedTeacher;
        _hasChanges = true;
      });
    }
  }

  Future<void> _saveCardAsImage() async {
    if (_isBusy || _teachers.isEmpty) return;
    setState(() {
      _isSavingImage = true;
      _isOperationInProgress = true;
    });

    try {
      final hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        await Gal.requestAccess(toAlbum: true);
      }

      final RenderRepaintBoundary boundary =
          _globalKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (byteData != null) {
        final Uint8List pngBytes = byteData.buffer.asUint8List();

        await Gal.putImageBytes(pngBytes, album: 'Teacher IDs');

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Teacher ID Card saved to gallery successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save image: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingImage = false;
          _isOperationInProgress = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.role == '1';
    final currentTeacher = _teachers.isEmpty ? null : _teachers[_currentIndex];

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_isBusy) {
          _leaveScreen();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.grey[200],
        appBar: AppBar(
          title: Text(
            currentTeacher?.name.isNotEmpty == true
                ? currentTeacher!.name
                : 'Teacher Details',
          ),
          actions: [
            IconButton(
              tooltip: 'Save card as image',
              icon: _isSavingImage
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_alt),
              onPressed: _isBusy ? null : _saveCardAsImage,
            ),
            if (canEdit)
              IconButton(
                tooltip: 'Update teacher',
                icon: const Icon(Icons.edit),
                onPressed: _isBusy ? null : _openEditScreen,
              ),
            if (canEdit)
              IconButton(
                tooltip: 'Delete teacher',
                icon: _isDeleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete),
                onPressed: _isBusy
                    ? null
                    : () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text("Delete Teacher"),
                            content: const Text(
                              "Are you sure you want to delete this teacher?",
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text("Cancel"),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _deleteTeacher();
                                },
                                child: const Text(
                                  "Delete",
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
              ),
          ],
        ),
        body: PageView.builder(
          controller: _pageController,
          physics: _isBusy
              ? const NeverScrollableScrollPhysics()
              : const AlwaysScrollableScrollPhysics(),
          itemCount: _teachers.length,
          onPageChanged: (index) {
            setState(() => _currentIndex = index);
          },
          itemBuilder: (context, index) {
            final teacher = _teachers[index];
            return SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: RepaintBoundary(
                        key: index == _currentIndex ? _globalKey : null,
                        child: Card(
                          elevation: 4,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final height = constraints.maxHeight;

                              const primaryColor = Color(0xFF0D2569);

                              return Stack(
                                children: [
                                  Positioned.fill(
                                    child: Image.asset(
                                      'assets/images/teacher.png',
                                      fit: BoxFit.cover,
                                    ),
                                  ),

                                  Positioned(
                                    top: height * 0.08,
                                    left: width * 0.00,
                                    right: width * 0.07,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Text(
                                          "ROYAL",
                                          style: TextStyle(
                                            fontSize: width * 0.035,
                                            color: primaryColor,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1,
                                          ),
                                        ),

                                        Transform.translate(
                                          offset: Offset(0, -height * 0.01),
                                          child: Text(
                                            "HANTHAWADDY",
                                            style: TextStyle(
                                              fontSize: width * 0.062,
                                              color: primaryColor,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ),

                                        Transform.translate(
                                          offset: Offset(0, -height * 0.02),
                                          child: Text(
                                            "INTERNATIONAL SCHOOL MYANMAR",
                                            style: TextStyle(
                                              fontSize: width * 0.018,
                                              color: primaryColor,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  Positioned(
                                    left: -width * 0.03,
                                    top: height * 0.17,
                                    bottom: height * 0.25,
                                    child: Container(
                                      alignment: Alignment.center,
                                      child: RotatedBox(
                                        quarterTurns: 3,
                                        child: Text(
                                          "TEACHER",
                                          style: TextStyle(
                                            fontSize: width * 0.16,
                                            color: primaryColor,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 6.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    left: width * 0.23,
                                    right: width * 0.05,
                                    bottom: height * 0.314,
                                    child: AspectRatio(
                                      aspectRatio: 3 / 4,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.transparent,
                                          image:
                                              teacher.photoUrl != null &&
                                                  teacher.photoUrl!.isNotEmpty
                                              ? DecorationImage(
                                                  image: NetworkImage(
                                                    teacher.photoUrl!,
                                                  ),
                                                  fit: BoxFit.contain,
                                                  alignment:
                                                      Alignment.bottomCenter,
                                                )
                                              : null,
                                        ),
                                        child:
                                            teacher.photoUrl == null ||
                                                teacher.photoUrl!.isEmpty
                                            ? Center(
                                                child: Icon(
                                                  Icons.person,
                                                  size: width * 0.25,
                                                  color: Colors.grey[400],
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    left: width * 0.24,
                                    right: width * 0.03,
                                    top: height * 0.74,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Expanded(
                                          child: Divider(
                                            color: Color(0xFFE48224),
                                            thickness: 1.5,
                                            endIndent: 10,
                                          ),
                                        ),
                                        Text(
                                          "TEACHER",
                                          style: TextStyle(
                                            fontSize: width * 0.045,
                                            color: const Color(0xFFE48224),
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                        const Expanded(
                                          child: Divider(
                                            color: Color(0xFFE48224),
                                            thickness: 1.5,
                                            indent: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  Positioned(
                                    left: width * 0.26,
                                    right: width * 0.05,
                                    top: height * 0.695,
                                    child: Container(
                                      alignment: Alignment.center,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          teacher.name.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: width * 0.06,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.5,
                                          ),
                                          maxLines: 1,
                                        ),
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    left: width * 0.3,
                                    right: width * 0.04,
                                    top: height * 0.792,
                                    bottom: height * 0.065,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _buildDataRow(
                                          "EMPLOYEE ID",
                                          teacher.employeeId.isNotEmpty
                                              ? teacher.employeeId
                                              : 'N/A',
                                          width,
                                          primaryColor,
                                        ),
                                        _buildDataRow(
                                          "SUBJECT",
                                          teacher.subject.isNotEmpty
                                              ? teacher.subject
                                              : 'N/A',
                                          width,
                                          primaryColor,
                                        ),
                                        _buildDataRow(
                                          "JOINING DATE",
                                          teacher.formattedJoiningDate,
                                          width,
                                          primaryColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDataRow(
    String label,
    String value,
    double cardWidth,
    Color textColor,
  ) {
    return Expanded(
      child: Row(
        children: [
          SizedBox(
            width: cardWidth * 0.28,
            child: Text(
              label,
              style: TextStyle(
                fontSize: cardWidth * 0.04,
                color: textColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          Text(
            ":",
            style: TextStyle(
              fontSize: cardWidth * 0.04,
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(width: cardWidth * 0.04),

          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: cardWidth * 0.04,
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
