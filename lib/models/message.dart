class Message {
  final String id;
  final String chatId;
  final String text;
  final int timestamp;
  final bool isMine;

  // New File Sharing Properties
  final bool isFile;
  final String? fileName;
  final String? filePath;
  final int? fileSize;

  Message({
    required this.id,
    required this.chatId,
    required this.text,
    required this.timestamp,
    required this.isMine,
    this.isFile = false,
    this.fileName,
    this.filePath,
    this.fileSize,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chatId': chatId,
      'text': text,
      'timestamp': timestamp,
      'isMine': isMine,
      'isFile': isFile,
      'fileName': fileName,
      'filePath': filePath,
      'fileSize': fileSize,
    };
  }

  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      id: map['id'],
      chatId: map['chatId'],
      text: map['text'],
      timestamp: map['timestamp'],
      isMine: map['isMine'],
      isFile: map['isFile'] ?? false,
      fileName: map['fileName'],
      filePath: map['filePath'],
      fileSize: map['fileSize'],
    );
  }
}
