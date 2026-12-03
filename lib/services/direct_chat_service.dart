import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter/services.dart';
import 'package:hism_management_system/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DirectChatConversation {
  const DirectChatConversation({
    required this.id,
    required this.participant1Id,
    required this.participant2Id,
    required this.profiles,
    this.lastMessage,
    this.lastMessageAt,
  });

  final String id;
  final String participant1Id;
  final String participant2Id;
  final Map<String, Profile> profiles;
  final Map<String, dynamic>? lastMessage;
  final DateTime? lastMessageAt;

  Profile? profileFor(String userId) => profiles[userId];
}

class DirectChatService {
  DirectChatService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const String bucketName = 'direct-chat-images';

  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<List<DirectChatConversation>> fetchConversations({
    required bool includeAll,
  }) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('An authenticated user is required to load chats.');
    }

    var query = _client
        .from('conversations')
        .select('id, participant_1, participant_2, last_message_at');
    if (!includeAll) {
      query = query.or('participant_1.eq.$userId,participant_2.eq.$userId');
    }
    final conversationRows = await query.order(
      'last_message_at',
      ascending: false,
      nullsFirst: false,
    );
    final conversations = (conversationRows as List)
        .cast<Map<String, dynamic>>();
    if (conversations.isEmpty) return [];

    final conversationIds = conversations
        .map((row) => row['id'].toString())
        .toList();
    final participantIds = conversations
        .expand((row) => [row['participant_1'], row['participant_2']])
        .whereType<Object>()
        .map((id) => id.toString())
        .toSet()
        .toList();

    final profileRows = await _client
        .from('profiles')
        .select('*')
        .inFilter('id', participantIds);
    final profiles = <String, Profile>{};
    for (final row in (profileRows as List).cast<Map<String, dynamic>>()) {
      final profile = Profile.fromMap(row);
      profiles[profile.id] = profile;
    }

    final messageRows = await _client
        .from('direct_messages')
        .select('conversation_id, content, image_url, created_at, deleted')
        .inFilter('conversation_id', conversationIds)
        .neq('deleted', 1)
        .order('created_at', ascending: false);
    final lastMessages = <String, Map<String, dynamic>>{};
    for (final row in (messageRows as List).cast<Map<String, dynamic>>()) {
      final conversationId = row['conversation_id']?.toString();
      if (conversationId != null) {
        lastMessages.putIfAbsent(conversationId, () => row);
      }
    }

    return conversations.map((row) {
      final lastMessageAt = _parseDate(row['last_message_at']);
      return DirectChatConversation(
        id: row['id'].toString(),
        participant1Id: row['participant_1'].toString(),
        participant2Id: row['participant_2'].toString(),
        profiles: profiles,
        lastMessage: lastMessages[row['id'].toString()],
        lastMessageAt: lastMessageAt,
      );
    }).toList();
  }

  Future<List<Profile>> fetchChatProfiles({
    required String excludingUserId,
  }) async {
    final rows = await _client.from('profiles').select('*').eq('deleted', 0);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(Profile.fromMap)
        .where(
          (profile) =>
              profile.id != excludingUserId &&
              (profile.role == '2' || profile.role == '3'),
        )
        .toList();
  }

  Future<Map<String, Profile>> fetchProfilesByIds(List<String> userIds) async {
    if (userIds.isEmpty) return {};

    final rows = await _client
        .from('profiles')
        .select('*')
        .inFilter('id', userIds.toSet().toList());
    final profiles = <String, Profile>{};
    for (final row in (rows as List).cast<Map<String, dynamic>>()) {
      final profile = Profile.fromMap(row);
      profiles[profile.id] = profile;
    }
    return profiles;
  }

  Future<String> findOrCreateConversation({
    required String currentUserId,
    required String otherUserId,
  }) async {
    if (currentUserId == otherUserId) {
      throw ArgumentError('A conversation requires two different users.');
    }

    final sortedIds = [currentUserId, otherUserId]..sort();
    await _client
        .from('conversations')
        .upsert(
          {'participant_1': sortedIds[0], 'participant_2': sortedIds[1]},
          onConflict: 'participant_1,participant_2',
          ignoreDuplicates: true,
        );

    final conversation = await _client
        .from('conversations')
        .select('id')
        .eq('participant_1', sortedIds[0])
        .eq('participant_2', sortedIds[1])
        .single();
    return conversation['id'].toString();
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String conversationId) {
    return _client
        .from('direct_messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .map(
          (rows) => rows
              .where((row) => row['deleted']?.toString() != '1')
              .cast<Map<String, dynamic>>()
              .toList(),
        );
  }

  String? resolveImageUrl({String? imageUrl, String? imagePath}) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) return url;

    final path = imagePath?.trim();
    if (path == null || path.isEmpty) return null;
    return _client.storage.from(bucketName).getPublicUrl(path);
  }

  Future<Uint8List> downloadImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(imageUrl, 'imageUrl', 'Must be a valid URL.');
    }

    final data = await NetworkAssetBundle(uri).load(imageUrl);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<void> sendMessage({
    required String conversationId,
    required String text,
    Uint8List? imageBytes,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated user is required to send a message.');
    }
    final trimmedText = text.trim();
    if (trimmedText.isEmpty && imageBytes == null) {
      throw ArgumentError('A message must include text, an image, or both.');
    }
    if (imageBytes != null && imageBytes.isEmpty) {
      throw ArgumentError.value(imageBytes, 'imageBytes', 'Must not be empty.');
    }

    String? imagePath;
    String? imageUrl;
    if (imageBytes != null) {
      final compressedBytes = await FlutterImageCompress.compressWithList(
        imageBytes,
        minWidth: 1280,
        minHeight: 1280,
        quality: 75,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (compressedBytes.isEmpty) {
        throw StateError('Image compression produced an empty file.');
      }

      imagePath =
          '$conversationId/${DateTime.now().toUtc().microsecondsSinceEpoch}_'
          '${user.id}.jpg';
      await _client.storage
          .from(bucketName)
          .uploadBinary(
            imagePath,
            compressedBytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      imageUrl = _client.storage.from(bucketName).getPublicUrl(imagePath);
    }

    try {
      await _client.from('direct_messages').insert({
        'conversation_id': conversationId,
        'sender_id': user.id,
        'content': trimmedText.isEmpty ? null : trimmedText,
        'image_url': imageUrl,
        'image_path': imagePath,
        'deleted': 0,
      });
    } catch (error) {
      if (imagePath != null) {
        Object? cleanupError;
        try {
          await _client.storage.from(bucketName).remove([imagePath]);
        } catch (removeError) {
          cleanupError = removeError;
        }
        if (cleanupError != null) {
          throw StateError(
            'Message was not saved ($error), and its uploaded image could '
            'not be removed ($cleanupError).',
          );
        }
      }
      rethrow;
    }
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}
