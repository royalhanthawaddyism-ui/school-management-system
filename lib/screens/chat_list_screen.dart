import 'package:flutter/material.dart';
import 'package:hism_management_system/models/profile.dart';
import 'package:hism_management_system/screens/direct_chat_room_screen.dart';
import 'package:hism_management_system/services/direct_chat_service.dart';
import 'package:intl/intl.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key, required this.role, this.service});

  final String role;
  final DirectChatService? service;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  late final DirectChatService _service;
  List<DirectChatConversation> _conversations = [];
  bool _isLoading = true;
  String? _error;

  bool get _isAdmin => widget.role == '1';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? DirectChatService();
    _loadConversations();
  }

  Future<void> _loadConversations({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final conversations = await _service.fetchConversations(
        includeAll: _isAdmin,
      );
      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _isLoading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _startConversation() async {
    final currentUserId = _service.currentUserId;
    if (currentUserId == null) {
      _showMessage('Unable to start a chat: no signed-in user was found.');
      return;
    }

    final selectedProfile = await Navigator.push<Profile>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatUserPickerScreen(
          service: _service,
          currentUserId: currentUserId,
        ),
      ),
    );
    if (selectedProfile == null || !mounted) return;

    try {
      final conversationId = await _service.findOrCreateConversation(
        currentUserId: currentUserId,
        otherUserId: selectedProfile.id,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DirectChatRoomScreen(
            conversationId: conversationId,
            role: widget.role,
            title: _profileName(selectedProfile),
            participant1Id: currentUserId,
            participant2Id: selectedProfile.id,
            service: _service,
          ),
        ),
      );
      if (mounted) await _loadConversations(showLoading: false);
    } catch (error) {
      if (mounted) _showMessage('Unable to open chat: $error');
    }
  }

  Future<void> _openConversation(DirectChatConversation conversation) async {
    final title = _isAdmin
        ? _conversationTitle(conversation)
        : _profileName(
            conversation.participant1Id == _service.currentUserId
                ? conversation.profileFor(conversation.participant2Id)
                : conversation.profileFor(conversation.participant1Id),
          );
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DirectChatRoomScreen(
          conversationId: conversation.id,
          role: widget.role,
          title: title,
          participant1Id: conversation.participant1Id,
          participant2Id: conversation.participant2Id,
          service: _service,
        ),
      ),
    );
    if (mounted) await _loadConversations(showLoading: false);
  }

  String _conversationTitle(DirectChatConversation conversation) {
    final first = conversation.profileFor(conversation.participant1Id);
    final second = conversation.profileFor(conversation.participant2Id);
    return '${_profileName(first)} ↔ ${_profileName(second)}';
  }

  String _profileName(Profile? profile) {
    if (profile == null) return 'Unknown user';
    final displayName = profile.displayName.trim();
    if (displayName.isNotEmpty) return displayName;
    final email = profile.email.trim();
    if (email.isEmpty) return 'Unknown user';
    return email.contains('@') ? email.split('@').first : email;
  }

  String _preview(DirectChatConversation conversation) {
    final message = conversation.lastMessage;
    if (message == null) return 'No messages yet';
    final content = message['content']?.toString().trim() ?? '';
    if (content.isNotEmpty) return content;
    final imageUrl = message['image_url']?.toString().trim() ?? '';
    if (imageUrl.isNotEmpty) return 'Photo';
    return 'Image removed';
  }

  String _formatTimestamp(DateTime? value) {
    if (value == null) return '';
    final yangonTime = value.toUtc().add(const Duration(hours: 6, minutes: 30));
    return DateFormat('d MMM, h:mm a', 'en_US').format(yangonTime);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildConversationTile(DirectChatConversation conversation) {
    final Profile? otherProfile =
        conversation.participant1Id == _service.currentUserId
        ? conversation.profileFor(conversation.participant2Id)
        : conversation.profileFor(conversation.participant1Id);
    final title = _isAdmin
        ? _conversationTitle(conversation)
        : _profileName(otherProfile);
    final roleLabel = _isAdmin
        ? '${conversation.profileFor(conversation.participant1Id)?.roleLabel ?? 'Unknown'}'
              ' ↔ ${conversation.profileFor(conversation.participant2Id)?.roleLabel ?? 'Unknown'}'
        : otherProfile?.roleLabel ?? 'Unknown role';
    final timestamp = _formatTimestamp(
      conversation.lastMessageAt ??
          _dateFromMessage(conversation.lastMessage?['created_at']),
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        onTap: () => _openConversation(conversation),
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(roleLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              _preview(conversation),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: timestamp.isEmpty
            ? null
            : Text(timestamp, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }

  DateTime? _dateFromMessage(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Unable to load chats: $_error'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadConversations,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => _loadConversations(showLoading: false),
              child: _conversations.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 160),
                        Center(child: Text('No conversations yet.')),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: _conversations.length,
                      itemBuilder: (context, index) =>
                          _buildConversationTile(_conversations[index]),
                    ),
            ),
      floatingActionButton: _isAdmin
          ? null
          : FloatingActionButton(
              tooltip: 'Start a chat',
              onPressed: _startConversation,
              child: const Icon(Icons.add),
            ),
    );
  }
}

class ChatUserPickerScreen extends StatefulWidget {
  const ChatUserPickerScreen({
    super.key,
    required this.service,
    required this.currentUserId,
  });

  final DirectChatService service;
  final String currentUserId;

  @override
  State<ChatUserPickerScreen> createState() => _ChatUserPickerScreenState();
}

class _ChatUserPickerScreenState extends State<ChatUserPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Profile> _profiles = [];
  bool _isLoading = true;
  String? _error;
  String _roleFilter = 'All';

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    try {
      final profiles = await widget.service.fetchChatProfiles(
        excludingUserId: widget.currentUserId,
      );
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  List<Profile> get _filteredProfiles {
    final search = _searchController.text.trim().toLowerCase();
    return _profiles.where((profile) {
      final roleMatches =
          _roleFilter == 'All' ||
          (_roleFilter == 'Teachers' && profile.role == '2') ||
          (_roleFilter == 'Parents' && profile.role == '3');
      final name = profile.displayName.toLowerCase();
      final email = profile.email.toLowerCase();
      return roleMatches && (name.contains(search) || email.contains(search));
    }).toList();
  }

  String _profileName(Profile profile) {
    final displayName = profile.displayName.trim();
    if (displayName.isNotEmpty) return displayName;
    final email = profile.email.trim();
    if (email.isEmpty) return 'Unknown user';
    return email.contains('@') ? email.split('@').first : email;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New chat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search users',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              children: ['All', 'Teachers', 'Parents']
                  .map(
                    (label) => ChoiceChip(
                      label: Text(label),
                      selected: _roleFilter == label,
                      onSelected: (_) => setState(() => _roleFilter = label),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text('Unable to load users: $_error'))
                : _filteredProfiles.isEmpty
                ? const Center(child: Text('No users found.'))
                : ListView.builder(
                    itemCount: _filteredProfiles.length,
                    itemBuilder: (context, index) {
                      final profile = _filteredProfiles[index];
                      return ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person_outline),
                        ),
                        title: Text(_profileName(profile)),
                        subtitle: Text(profile.roleLabel),
                        onTap: () => Navigator.pop(context, profile),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
