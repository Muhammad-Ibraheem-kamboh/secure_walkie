import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat.dart';
import '../models/message.dart';

class DatabaseService {
  static const String _chatsKey = 'chats_data';
  static const String _messagesPrefix = 'messages_data_';

  // --- CHAT OPERATIONS ---
  static Future<void> saveChat(Chat chat) async {
    final prefs = await SharedPreferences.getInstance();
    List<Chat> chats = await getChats();

    // Avoid duplicates
    if (!chats.any((c) => c.id == chat.id)) {
      chats.add(chat);
      List<String> jsonChats = chats
          .map((c) => json.encode(c.toMap()))
          .toList();
      await prefs.setStringList(_chatsKey, jsonChats);
    }
  }

  /// Securely wipes all messages and the chat instance from local storage
  static Future<void> deleteChat(String chatId) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Delete message storage key for this chat
    await prefs.remove(_messagesPrefix + chatId);

    // 2. Remove chat from the main chat list
    List<Chat> chats = await getChats();
    chats.removeWhere((c) => c.id == chatId);
    List<String> jsonChats = chats.map((c) => json.encode(c.toMap())).toList();
    await prefs.setStringList(_chatsKey, jsonChats);
  }

  static Future<List<Chat>> getChats() async {
    final prefs = await SharedPreferences.getInstance();
    List<String>? jsonChats = prefs.getStringList(_chatsKey);
    if (jsonChats == null) return [];

    List<Chat> chats = jsonChats
        .map((str) => Chat.fromMap(json.decode(str)))
        .toList();
    // Sort by most recent timestamp
    chats.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return chats;
  }

  // --- MESSAGE OPERATIONS ---
  static Future<void> saveMessage(Message msg) async {
    final prefs = await SharedPreferences.getInstance();
    String key = _messagesPrefix + msg.chatId;

    List<Message> messages = await getMessages(msg.chatId);
    messages.add(msg);
    List<String> jsonMsgs = messages
        .map((m) => json.encode(m.toMap()))
        .toList();
    await prefs.setStringList(key, jsonMsgs);

    // Update the last message preview in the Chat list
    List<Chat> chats = await getChats();
    int chatIndex = chats.indexWhere((c) => c.id == msg.chatId);
    if (chatIndex != -1) {
      chats[chatIndex].lastMessage = msg.text;
      List<String> jsonChats = chats
          .map((c) => json.encode(c.toMap()))
          .toList();
      await prefs.setStringList(_chatsKey, jsonChats);
    }
  }

  static Future<List<Message>> getMessages(String chatId) async {
    final prefs = await SharedPreferences.getInstance();
    String key = _messagesPrefix + chatId;
    List<String>? jsonMsgs = prefs.getStringList(key);
    if (jsonMsgs == null) return [];

    return jsonMsgs.map((str) => Message.fromMap(json.decode(str))).toList();
  }
}
