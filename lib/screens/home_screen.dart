import 'package:flutter/material.dart';
import '../models/chat.dart';
import '../services/database_service.dart';
import '../services/network_service.dart';
import '../services/preferences_service.dart';
import 'chat_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Chat> _chats = [];
  List<NetworkPeer> _onlinePeers = [];
  final NetworkService _networkService = NetworkService();
  String _currentUsername = "Device User";

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    String? storedName = await PreferencesService.getUsername();
    if (storedName != null && storedName.isNotEmpty) {
      _currentUsername = storedName;
    }

    await _loadChats();

    // Start UDP discovery & TCP Server
    await _networkService.startService(_currentUsername);

    // Listen to discovered network peers
    _networkService.peersStream.listen((peers) {
      if (mounted) {
        setState(() {
          _onlinePeers = peers;
        });
      }
    });
  }

  Future<void> _loadChats() async {
    List<Chat> loadedChats = await DatabaseService.getChats();
    if (mounted) {
      setState(() {
        _chats = loadedChats;
      });
    }
  }

  void _openChat(Chat chat) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)),
    );
    _loadChats();
  }

  void _startChatWithPeer(NetworkPeer peer) async {
    Chat newChat = Chat(
      id: peer.ipAddress, // IP address serves as unique chat ID
      name: "${peer.username} (${peer.ipAddress})",
      lastMessage: "Connected via LAN",
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );

    await DatabaseService.saveChat(newChat);
    _openChat(newChat);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Secure Walkie ($_currentUsername)"),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _initApp();
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Discovered LAN Devices Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: 0.3),
            child: Row(
              children: [
                const Icon(Icons.wifi_tethering, size: 20),
                const SizedBox(width: 8),
                Text(
                  "Discovered LAN Devices (${_onlinePeers.length})",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          // Horizontal list of online peers
          SizedBox(
            height: 85,
            child: _onlinePeers.isEmpty
                ? const Center(
                    child: Text(
                      "Searching for nearby devices on LAN...",
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _onlinePeers.length,
                    itemBuilder: (context, index) {
                      final peer = _onlinePeers[index];
                      return InkWell(
                        onTap: () => _startChatWithPeer(peer),
                        child: Container(
                          width: 90,
                          margin: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                child: Text(
                                  peer.username[0].toUpperCase(),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                peer.username,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          const Divider(),

          // Local Chats Section
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              "Recent Chats",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),

          Expanded(
            child: _chats.isEmpty
                ? const Center(
                    child: Text(
                      "No active chats. Tap an online peer above to start.",
                    ),
                  )
                : ListView.builder(
                    itemCount: _chats.length,
                    itemBuilder: (context, index) {
                      final chat = _chats[index];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(chat.name[0].toUpperCase()),
                        ),
                        title: Text(chat.name),
                        subtitle: Text(chat.lastMessage),
                        onTap: () => _openChat(chat),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
