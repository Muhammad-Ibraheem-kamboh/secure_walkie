import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Map<String, String>> chats = [];

  void addDummyChat() {
    setState(() {
      chats.insert(0, {
        "name": "User ${chats.length + 1}",
        "message": "Hello from Secure Walkie",
        "time": "Now",
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Secure Walkie"),
        actions: const [
          Padding(padding: EdgeInsets.all(10), child: Icon(Icons.search)),
          Padding(padding: EdgeInsets.all(10), child: Icon(Icons.more_vert)),
        ],
      ),

      body: chats.isEmpty
          ? const Center(
              child: Text("No Chats Yet", style: TextStyle(fontSize: 24)),
            )
          : ListView.builder(
              itemCount: chats.length,
              itemBuilder: (context, index) {
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(chats[index]["name"]!),
                  subtitle: Text(chats[index]["message"]!),
                  trailing: Text(chats[index]["time"]!),
                );
              },
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: addDummyChat,
        child: const Icon(Icons.chat),
      ),
    );
  }
}
