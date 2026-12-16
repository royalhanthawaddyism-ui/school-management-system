import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hism_management_system/models/student.dart';
import 'package:hism_management_system/screens/student_insert_update_screen.dart';

void main() {
  testWidgets('Date of birth field uses a calendar picker', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: StudentInsertUpdateScreen()),
    );

    final dobField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Date of Birth',
      ),
    );

    expect(dobField.readOnly, isTrue);
    expect(dobField.onTap, isNotNull);
    expect(dobField.decoration?.suffixIcon, isA<IconButton>());
  });

  testWidgets('edit form shows the existing parent without opening a dialog', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StudentInsertUpdateScreen(
          student: const Student(
            studentId: 'S-1',
            name: 'Student',
            parentId: 'parent-1',
            parentName: 'Father / Mother',
            year: 'Year 1',
            photoUrl: '',
            gender: 'female',
          ),
        ),
      ),
    );
    await tester.pump();

    final parentField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Selected Parent',
      ),
    );
    final parentOptionField = tester.widget<DropdownButtonFormField<String>>(
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String> &&
            widget.decoration.labelText == 'Parent Information',
      ),
    );
    final genderField = tester.widget<DropdownButtonFormField<String>>(
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String> &&
            widget.decoration.labelText == 'Gender',
      ),
    );

    expect(parentField.controller?.text, 'Father / Mother');
    expect(parentOptionField.initialValue, 'Existing');
    expect(genderField.initialValue, 'Female');
    expect(find.byType(AlertDialog), findsNothing);
  });
}
