import 'package:flutter/material.dart';
import 'package:hism_management_system/controllers/teacher_controller.dart';
import 'package:hism_management_system/models/teacher.dart';

class TeacherInsertUpdateScreen extends StatefulWidget {
  const TeacherInsertUpdateScreen({super.key, this.teacher});

  final Teacher? teacher;

  @override
  State<TeacherInsertUpdateScreen> createState() =>
      _TeacherInsertUpdateScreenState();
}

class _TeacherInsertUpdateScreenState extends State<TeacherInsertUpdateScreen> {
  late final TeacherController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TeacherController();
    _controller.addListener(_refresh);

    if (widget.teacher != null) {
      _controller.populateFromTeacher(widget.teacher!);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_refresh);
    _controller.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _saveTeacher() async {
    final saved = await _controller.saveTeacherResult(
      context: context,
      formKey: _controller.formKey,
    );

    if (saved != null && mounted) {
      Navigator.pop<Teacher>(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.teacher != null;

    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Update Teacher' : 'Add Teacher')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _controller.formKey,
            child: ListView(
              children: [
                // --- Employee ID ---
                TextFormField(
                  controller: _controller.employeeIdController,
                  decoration: const InputDecoration(
                    labelText: 'Employee ID',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Employee ID is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // --- Name ---
                TextFormField(
                  controller: _controller.nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // --- Department ---
                TextFormField(
                  controller: _controller.departmentController,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Department is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // --- Position ---
                TextFormField(
                  controller: _controller.positionController,
                  decoration: const InputDecoration(
                    labelText: 'Position',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _controller.dobController,
                  readOnly: true,
                  onTap: () => _controller.pickDob(context: context),
                  decoration: InputDecoration(
                    labelText: 'Date of Birth (D.O.B)',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.calendar_today),
                      onPressed: () => _controller.pickDob(context: context),
                    ),
                  ),
                  validator: (value) {
                    if (_controller.selectedDob == null) {
                      return 'Date of Birth is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  initialValue: _controller.selectedGender,
                  decoration: const InputDecoration(
                    labelText: 'Gender',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Male', child: Text('Male')),
                    DropdownMenuItem(value: 'Female', child: Text('Female')),
                  ],
                  onChanged: (value) {
                    _controller.setGender(value);
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Gender is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _controller.phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _controller.addressController,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                OutlinedButton.icon(
                  onPressed: _controller.isSaving
                      ? null
                      : () => _controller.pickPhoto(context: context),
                  icon: const Icon(Icons.photo_camera),
                  label: Text(
                    _controller.selectedPhoto == null
                        ? 'Select Teacher Photo'
                        : 'Change Teacher Photo',
                  ),
                ),
                if (_controller.selectedPhoto != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Selected: ${_controller.selectedPhoto!.name}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Photo must be under 1 MB.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 12),

                // --- Joining Date ---
                TextFormField(
                  controller: _controller.joiningDateController,
                  readOnly: true,
                  onTap: () => _controller.pickJoiningDate(context: context),
                  decoration: InputDecoration(
                    labelText: 'Joining Date',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.calendar_today),
                      onPressed: () =>
                          _controller.pickJoiningDate(context: context),
                    ),
                  ),
                  validator: (value) {
                    if (_controller.selectedJoiningDate == null) {
                      return 'Joining Date is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // --- Save Button ---
                ElevatedButton(
                  onPressed: _controller.isSaving ? null : _saveTeacher,
                  child: _controller.isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : Text(isEditing ? 'Update Teacher' : 'Save Teacher'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
