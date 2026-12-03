import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hism_management_system/models/profile.dart';
import 'package:hism_management_system/screens/chat_list_screen.dart';
import 'package:hism_management_system/screens/direct_chat_room_screen.dart';
import 'package:hism_management_system/services/direct_chat_service.dart';

class _FakeDirectChatService implements DirectChatService {
  _FakeDirectChatService({
    this.userId,
    this.messages = const [],
    this.profiles = const [],
    this.conversations = const [],
  });

  final String? userId;
  final List<Map<String, dynamic>> messages;
  final List<Profile> profiles;
  final List<DirectChatConversation> conversations;

  @override
  String? get currentUserId => userId;

  @override
  Future<List<DirectChatConversation>> fetchConversations({
    required bool includeAll,
  }) async => conversations;

  @override
  Future<List<Profile>> fetchChatProfiles({
    required String excludingUserId,
  }) async => profiles
      .where(
        (profile) =>
            profile.id != excludingUserId &&
            (profile.role == '2' || profile.role == '3'),
      )
      .toList();

  @override
  Future<Map<String, Profile>> fetchProfilesByIds(List<String> userIds) async =>
      {
        for (final profile in profiles)
          if (userIds.contains(profile.id)) profile.id: profile,
      };

  @override
  Future<String> findOrCreateConversation({
    required String currentUserId,
    required String otherUserId,
  }) async => 'conversation-id';

  @override
  Stream<List<Map<String, dynamic>>> watchMessages(String conversationId) =>
      Stream.value(messages);

  @override
  String? resolveImageUrl({String? imageUrl, String? imagePath}) =>
      imageUrl?.trim().isNotEmpty == true
      ? imageUrl
      : imagePath?.trim().isNotEmpty == true
      ? 'https://example.com/${imagePath!.trim()}'
      : null;

  @override
  Future<Uint8List> downloadImage(String imageUrl) async => Uint8List(0);

  @override
  Future<void> sendMessage({
    required String conversationId,
    required String text,
    Uint8List? imageBytes,
  }) async {}
}

void main() {
  testWidgets('admin sees a name once for each consecutive sender group', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeDirectChatService(
      userId: 'admin-id',
      profiles: const [
        Profile(
          id: 'teacher-id',
          email: 'teacher@hism.school',
          role: '2',
          displayName: 'Teacher Alice',
        ),
        Profile(
          id: 'parent-id',
          email: 'parent@hism.school',
          role: '3',
          displayName: 'Parent Bob',
        ),
      ],
      messages: [
        {
          'content': 'Teacher message one',
          'deleted': 0,
          'sender_id': 'teacher-id',
        },
        {
          'content': 'Teacher message two',
          'deleted': 0,
          'sender_id': 'teacher-id',
        },
        {'content': 'Parent message', 'deleted': 0, 'sender_id': 'parent-id'},
        {
          'content': 'Teacher message three',
          'deleted': 0,
          'sender_id': 'teacher-id',
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DirectChatRoomScreen(
          conversationId: 'conversation-id',
          role: '1',
          title: 'Teacher ↔ Parent',
          participant1Id: 'teacher-id',
          participant2Id: 'parent-id',
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teacher Alice'), findsNWidgets(2));
    expect(find.text('Parent Bob'), findsOneWidget);
    final senderLabel = tester.widget<Text>(find.text('Teacher Alice').first);
    expect(senderLabel.style?.fontSize, 12);
    expect(senderLabel.style?.fontWeight, FontWeight.w700);
    expect(senderLabel.style?.letterSpacing, 0.2);
    final firstMessageCard = find.ancestor(
      of: find.text('Teacher message one'),
      matching: find.byType(Card),
    );
    final secondMessageCard = find.ancestor(
      of: find.text('Teacher message two'),
      matching: find.byType(Card),
    );
    expect(
      tester.widget<Card>(firstMessageCard).margin,
      const EdgeInsets.fromLTRB(12, 0, 12, 5),
    );
    expect(
      tester.widget<Card>(secondMessageCard).margin,
      const EdgeInsets.fromLTRB(12, 0, 12, 5),
    );
    final firstGroupSpacing = find.ancestor(
      of: find.text('Teacher Alice').first,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Padding &&
            widget.padding == const EdgeInsets.only(top: 10),
      ),
    );
    final nextMessageSpacing = find.ancestor(
      of: find.text('Teacher message two'),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Padding &&
            widget.padding == const EdgeInsets.only(top: 3),
      ),
    );
    expect(
      tester.widget<Padding>(firstGroupSpacing).padding,
      const EdgeInsets.only(top: 10),
    );
    expect(
      tester.widget<Padding>(nextMessageSpacing).padding,
      const EdgeInsets.only(top: 3),
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 6,
      ),
      findsNWidgets(3),
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 1,
      ),
      findsNWidgets(3),
    );
  });

  testWidgets('participant sees the other sender name but not their own', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeDirectChatService(
      userId: 'teacher-id',
      profiles: const [
        Profile(
          id: 'teacher-id',
          email: 'teacher@hism.school',
          role: '2',
          displayName: 'Teacher Alice',
        ),
        Profile(
          id: 'parent-id',
          email: 'parent@hism.school',
          role: '3',
          displayName: 'Parent Bob',
        ),
      ],
      messages: [
        {
          'content': 'Teacher message one',
          'deleted': 0,
          'sender_id': 'teacher-id',
        },
        {
          'content': 'Teacher message two',
          'deleted': 0,
          'sender_id': 'teacher-id',
        },
        {'content': 'Parent message', 'deleted': 0, 'sender_id': 'parent-id'},
        {
          'content': 'Teacher message three',
          'deleted': 0,
          'sender_id': 'teacher-id',
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DirectChatRoomScreen(
          conversationId: 'conversation-id',
          role: '2',
          title: 'Conversation',
          participant1Id: 'teacher-id',
          participant2Id: 'parent-id',
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teacher Alice'), findsNothing);
    expect(find.text('Parent Bob'), findsOneWidget);
  });

  testWidgets('admin chat list shows both participants and roles', (
    tester,
  ) async {
    final service = _FakeDirectChatService(
      userId: 'admin-id',
      conversations: [
        DirectChatConversation(
          id: 'conversation-id',
          participant1Id: 'teacher-id',
          participant2Id: 'parent-id',
          profiles: {
            'teacher-id': const Profile(
              id: 'teacher-id',
              email: 'teacher@hism.school',
              role: '2',
              displayName: 'Alice',
            ),
            'parent-id': const Profile(
              id: 'parent-id',
              email: 'parent@hism.school',
              role: '3',
              displayName: 'Ben',
            ),
          },
          lastMessage: const {
            'content': 'Latest message',
            'created_at': '2026-12-03T02:00:00Z',
          },
          lastMessageAt: DateTime.parse('2026-12-03T02:00:00Z'),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ChatListScreen(role: '1', service: service),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alice ↔ Ben'), findsOneWidget);
    expect(find.text('Teacher ↔ Parent'), findsOneWidget);
    expect(find.text('Latest message'), findsOneWidget);
    expect(find.text('3 Dec, 8:30 AM'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('admin observers see a read-only room and removed-image text', (
    tester,
  ) async {
    final service = _FakeDirectChatService(
      userId: 'admin-id',
      messages: [
        {
          'content': 'This deleted message must be hidden',
          'deleted': 1,
          'sender_id': 'teacher-id',
        },
        {
          'content': null,
          'created_at': '2026-12-03T02:00:00Z',
          'deleted': 0,
          'image_path': 'conversation-id/expired.jpg',
          'image_url': null,
          'sender_id': 'teacher-id',
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DirectChatRoomScreen(
          conversationId: 'conversation-id',
          role: '1',
          title: 'Teacher ↔ Parent',
          participant1Id: 'teacher-id',
          participant2Id: 'parent-id',
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Read-only monitoring'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Image removed or unavailable'), findsOneWidget);
    expect(find.text('This deleted message must be hidden'), findsNothing);
  });

  testWidgets('chat image bubbles expose a gallery download action', (
    tester,
  ) async {
    final service = _FakeDirectChatService(
      userId: 'teacher-id',
      messages: [
        {
          'content': null,
          'deleted': 0,
          'image_url': 'https://example.com/photo.jpg',
          'sender_id': 'parent-id',
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DirectChatRoomScreen(
          conversationId: 'conversation-id',
          role: '2',
          title: 'Parent',
          participant1Id: 'teacher-id',
          participant2Id: 'parent-id',
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Save image to gallery'), findsOneWidget);
  });

  testWidgets('user picker searches and filters eligible roles', (
    tester,
  ) async {
    final service = _FakeDirectChatService(
      userId: 'teacher-id',
      profiles: const [
        Profile(id: 'teacher-id', email: 'current@hism.school', role: '2'),
        Profile(id: 'another-teacher', email: 'teacher@hism.school', role: '2'),
        Profile(id: 'parent-id', email: 'parent@hism.school', role: '3'),
        Profile(id: 'admin-id', email: 'admin@hism.school', role: '1'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChatUserPickerScreen(
          service: service,
          currentUserId: 'teacher-id',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('teacher'), findsOneWidget);
    expect(find.text('parent'), findsOneWidget);
    expect(find.text('admin'), findsNothing);
    expect(find.text('current'), findsNothing);

    await tester.enterText(find.byType(TextField), 'parent');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('teacher'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Parents'));
    await tester.pumpAndSettle();
    expect(find.text('parent'), findsOneWidget);
    expect(find.text('teacher'), findsNothing);
  });
}
