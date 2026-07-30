import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import '../models/chat.dart';
import '../models/message.dart';
import '../services/database_service.dart';
import '../services/file_service.dart';
import '../services/network_service.dart';
import '../services/preferences_service.dart';

class ChatScreen extends StatefulWidget {
  final Chat chat;
  const ChatScreen({super.key, required this.chat});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Message> _messages = [];
  String _myUsername = "User";

  @override
  void initState() {
    super.initState();
    _initialLoad();

    NetworkService.onMessageReceived = () {
      if (mounted) {
        _loadMessages();
      }
    };
  }

  Future<void> _initialLoad() async {
    await _loadMyUsername();
    await _loadMessages();
  }

  Future<void> _loadMyUsername() async {
    final username = await PreferencesService.getUsername();
    if (mounted) {
      setState(() {
        _myUsername = (username != null && username.isNotEmpty)
            ? username
            : "User";
      });
    }
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    NetworkService.onMessageReceived = null;
    super.dispose();
  }

  Future<void> _loadMessages() async {
    List<Message> msgs = await DatabaseService.getMessages(widget.chat.id);
    if (!mounted) return;
    setState(() {
      _messages = msgs;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  String _formatTime(int epochMs) {
    final dateTime = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final hour = dateTime.hour == 0
        ? 12
        : (dateTime.hour > 12 ? dateTime.hour - 12 : dateTime.hour);
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    _msgController.clear();

    final newMessage = Message(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      chatId: widget.chat.id,
      text: text,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      isMine: true,
    );

    await _saveAndDisplayMessage(newMessage);
    await NetworkService.sendMessagePayload(
      widget.chat.id,
      newMessage,
      _myUsername,
    );
  }

  Future<void> _pickAndSendFile() async {
    final file = await FileService.pickFile();
    if (file == null) return;

    final newMessage = Message(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      chatId: widget.chat.id,
      text: "Sent a file",
      timestamp: DateTime.now().millisecondsSinceEpoch,
      isMine: true,
      isFile: true,
      fileName: file.name,
      filePath: file.path,
      fileSize: file.size,
    );

    await _saveAndDisplayMessage(newMessage);
    await NetworkService.sendMessagePayload(
      widget.chat.id,
      newMessage,
      _myUsername,
    );
  }

  Future<void> _saveAndDisplayMessage(Message message) async {
    setState(() {
      _messages.add(message);
    });
    _scrollToBottom();
    await DatabaseService.saveMessage(message);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: colorScheme.primaryContainer,
              child: Text(
                widget.chat.name.isNotEmpty
                    ? widget.chat.name[0].toUpperCase()
                    : '?',
                style: const TextStyle(fontSize: 14),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(widget.chat.name, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            tooltip: 'Clear Chat',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await DatabaseService.deleteChat(widget.chat.id);
              if (!mounted) return;
              setState(() {
                _messages.clear();
              });
              messenger.showSnackBar(
                const SnackBar(content: Text('Secure chat wiped.')),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(10),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final isMe = msg.isMine;

                  return Align(
                    alignment: isMe
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? colorScheme.primary
                            : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(16),
                          topRight: const Radius.circular(16),
                          bottomLeft: isMe
                              ? const Radius.circular(16)
                              : const Radius.circular(4),
                          bottomRight: isMe
                              ? const Radius.circular(4)
                              : const Radius.circular(16),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: isMe
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          if (msg.isFile)
                            InkWell(
                              onTap: () async {
                                if (msg.filePath != null &&
                                    msg.filePath!.isNotEmpty) {
                                  final result = await OpenFile.open(
                                    msg.filePath,
                                  );
                                  if (result.type != ResultType.done &&
                                      context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not open file: ${result.message}',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.insert_drive_file,
                                    color: isMe ? Colors.white : Colors.black87,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          msg.fileName ?? "Unknown File",
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            decoration:
                                                TextDecoration.underline,
                                            color: isMe
                                                ? Colors.white
                                                : Colors.black87,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          FileService.formatBytes(
                                            msg.fileSize ?? 0,
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isMe
                                                ? Colors.white70
                                                : Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Text(
                              msg.text,
                              style: TextStyle(
                                fontSize: 15,
                                color: isMe
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurface,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            _formatTime(msg.timestamp),
                            style: TextStyle(
                              fontSize: 10,
                              color: isMe ? Colors.white70 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.attach_file),
                    onPressed: _pickAndSendFile,
                    color: colorScheme.primary,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      decoration: InputDecoration(
                        hintText: 'Message',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: colorScheme.primary,
                    child: IconButton(
                      icon: Icon(Icons.send, color: colorScheme.onPrimary),
                      onPressed: _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
