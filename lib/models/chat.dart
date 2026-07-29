class Chat {
  final String id;
  final String name;
  String lastMessage;
  final int timestamp;

  Chat({
    required this.id,
    required this.name,
    this.lastMessage = '',
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'lastMessage': lastMessage,
      'timestamp': timestamp,
    };
  }

  factory Chat.fromMap(Map<String, dynamic> map) {
    return Chat(
      id: map['id'],
      name: map['name'],
      lastMessage: map['lastMessage'] ?? '',
      timestamp: map['timestamp'],
    );
  }
}
