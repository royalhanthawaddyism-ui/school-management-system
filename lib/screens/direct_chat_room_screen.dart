import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:hism_management_system/models/profile.dart';
import 'package:hism_management_system/services/direct_chat_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

class DirectChatRoomScreen extends StatefulWidget {
  const DirectChatRoomScreen({
    super.key,
    required this.conversationId,
    required this.role,
    required this.title,
    this.participant1Id,
    this.participant2Id,
    this.service,
  });

  final String conversationId;
  final String role;
  final String title;
  final String? participant1Id;
  final String? participant2Id;
  final DirectChatService? service;

  @override
  State<DirectChatRoomScreen> createState() => _DirectChatRoomScreenState();
}

class _DirectChatRoomScreenState extends State<DirectChatRoomScreen> {
  final TextEditingController _textController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  late final DirectChatService _service;
  late final Stream<List<Map<String, dynamic>>> _messagesStream;

  Map<String, Profile> _participantProfiles = {};
  Uint8List? _selectedImageBytes;
  bool _isSending = false;
  final Set<String> _downloadingImageUrls = {};

  String? get _currentUserId => _service.currentUserId;

  bool get _isParticipant =>
      _currentUserId != null &&
      (_currentUserId == widget.participant1Id ||
          _currentUserId == widget.participant2Id);

  bool get _isAdminObserver => widget.role == '1' && !_isParticipant;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? DirectChatService();
    _messagesStream = _service.watchMessages(widget.conversationId);
    _loadParticipantProfiles();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final image = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
      });
    } catch (error) {
      if (mounted) _showMessage('Unable to choose photo: $error');
    }
  }

  Future<void> _loadParticipantProfiles() async {
    final userIds = {
      widget.participant1Id,
      widget.participant2Id,
      _currentUserId,
    }.whereType<String>().where((id) => id.isNotEmpty).toList();
    if (userIds.isEmpty) return;

    try {
      final profiles = await _service.fetchProfilesByIds(userIds);
      if (!mounted) return;
      setState(() => _participantProfiles = profiles);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to load chat participant names: $error');
    }
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    final imageBytes = _selectedImageBytes;
    if (_isSending || (text.isEmpty && imageBytes == null)) return;
    setState(() => _isSending = true);
    try {
      await _service.sendMessage(
        conversationId: widget.conversationId,
        text: text,
        imageBytes: imageBytes,
      );
      if (!mounted) return;
      _textController.clear();
      setState(() {
        _selectedImageBytes = null;
      });
    } catch (error) {
      if (mounted) _showMessage('Unable to send message: $error');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _formatTimestamp(Object? value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return null;
    final yangonTime = parsed.toUtc().add(
      const Duration(hours: 6, minutes: 30),
    );
    return DateFormat('d MMM yyyy, h:mm a', 'en_US').format(yangonTime);
  }

  String _senderName(Object? senderId) {
    final profile = _participantProfiles[senderId?.toString()];
    if (profile == null) return 'Unknown user';
    final displayName = profile.displayName.trim();
    if (displayName.isNotEmpty) return displayName;
    final email = profile.email.trim();
    if (email.isEmpty) return 'Unknown user';
    return email.contains('@') ? email.split('@').first : email;
  }

  Future<void> _downloadImage(String imageUrl) async {
    if (_downloadingImageUrls.contains(imageUrl)) return;
    setState(() => _downloadingImageUrls.add(imageUrl));

    try {
      final imageBytes = await _service.downloadImage(imageUrl);
      final hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        await Gal.requestAccess(toAlbum: true);
      }
      await Gal.putImageBytes(imageBytes, album: 'Direct Chat');
      if (mounted) _showMessage('Image saved to gallery.');
    } catch (error) {
      if (mounted) _showMessage('Unable to save image: $error');
    } finally {
      if (mounted) {
        setState(() => _downloadingImageUrls.remove(imageUrl));
      }
    }
  }

  Widget _buildMessage(
    Map<String, dynamic> message, {
    required bool showSenderName,
    required bool isFirstInGroup,
  }) {
    final isMe = message['sender_id']?.toString() == _currentUserId;
    final content = message['content']?.toString().trim() ?? '';
    final imageUrl = message['image_url']?.toString();
    final imagePath = message['image_path']?.toString();
    final resolvedImageUrl = imageUrl?.trim().isNotEmpty == true
        ? _service.resolveImageUrl(imageUrl: imageUrl, imagePath: imagePath)
        : null;
    final hasContent = content.isNotEmpty;
    final hasImage = resolvedImageUrl != null;
    final timestamp = _formatTimestamp(message['created_at']);
    final isDownloadingImage =
        hasImage && _downloadingImageUrls.contains(resolvedImageUrl);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 2 / 3,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: isFirstInGroup ? 10 : 3),
          child: Column(
            crossAxisAlignment: isMe
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSenderName) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _senderName(message['sender_id']),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
              ],
              Card(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 5),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasContent)
                        Padding(
                          padding: EdgeInsets.only(bottom: hasImage ? 8 : 0),
                          child: Text(content),
                        ),
                      if (hasImage)
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                resolvedImageUrl,
                                width: 240,
                                height: 240,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const SizedBox(
                                      width: 240,
                                      height: 80,
                                      child: Center(
                                        child: Text('Photo unavailable'),
                                      ),
                                    ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  tooltip: 'Save image to gallery',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 36,
                                    height: 36,
                                  ),
                                  onPressed: isDownloadingImage
                                      ? null
                                      : () => _downloadImage(resolvedImageUrl),
                                  icon: isDownloadingImage
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.download,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else if (!hasContent)
                        const Text(
                          'Image removed or unavailable',
                          style: TextStyle(color: Colors.grey),
                        ),
                      if (timestamp != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            timestamp,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Material(
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_selectedImageBytes != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _selectedImageBytes!,
                            width: 76,
                            height: 76,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 28,
                              height: 28,
                            ),
                            onPressed: _isSending
                                ? null
                                : () => setState(() {
                                    _selectedImageBytes = null;
                                  }),
                            icon: const Icon(Icons.cancel, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Choose photo',
                    onPressed: _isSending ? null : _pickImage,
                    icon: const Icon(Icons.image_outlined),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      enabled: !_isSending,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: _isSending ? null : _sendMessage,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          if (_isAdminObserver)
            Material(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: const SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Read-only monitoring: you are not a participant in this conversation.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _messagesStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Unable to load messages: ${snapshot.error}'),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = (snapshot.data ?? [])
                    .where((message) => message['deleted']?.toString() != '1')
                    .toList();
                if (messages.isEmpty) {
                  return const Center(child: Text('No messages yet.'));
                }
                return ListView.builder(
                  reverse: true,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final messageIndex = messages.length - 1 - index;
                    final message = messages[messageIndex];
                    final previousMessage = messageIndex > 0
                        ? messages[messageIndex - 1]
                        : null;
                    final isMe =
                        message['sender_id']?.toString() == _currentUserId;
                    final isFirstFromSender =
                        previousMessage == null ||
                        previousMessage['sender_id']?.toString() !=
                            message['sender_id']?.toString();
                    return _buildMessage(
                      message,
                      isFirstInGroup: isFirstFromSender,
                      showSenderName:
                          isFirstFromSender && (_isAdminObserver || !isMe),
                    );
                  },
                );
              },
            ),
          ),
          if (_isParticipant) _buildComposer(),
        ],
      ),
    );
  }
}
