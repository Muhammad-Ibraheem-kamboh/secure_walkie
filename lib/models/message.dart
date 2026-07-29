class Message {
  final String id;
  final String chatId;
  final String text;
  final int timestamp;
  final bool isMine;

  Message({
    required this.id,
    required this.chatId,
    required this.text,
    required this.timestamp,
    required this.isMine,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chatId': chatId,
      'text': text,
      'timestamp': timestamp,
      'isMine': isMine,
    };
  }

  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      id: map['id'],
      chatId: map['chatId'],
      text: map['text'],
      timestamp: map['timestamp'],
      isMine: map['isMine'],
    );
  }
}
