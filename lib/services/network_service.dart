import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/message.dart';
import '../services/database_service.dart';

class NetworkPeer {
  final String username;
  final String ipAddress;
  final DateTime lastSeen;

  NetworkPeer({
    required this.username,
    required this.ipAddress,
    required this.lastSeen,
  });
}

class NetworkService {
  static const int udpPort = 45454;
  static const int tcpPort = 45455;

  RawDatagramSocket? _udpSocket;
  ServerSocket? _tcpServer;

  final Map<String, NetworkPeer> _discoveredPeers = {};
  final StreamController<List<NetworkPeer>> _peersController =
      StreamController.broadcast();

  Stream<List<NetworkPeer>> get peersStream => _peersController.stream;
  static Function()? onMessageReceived;

  Future<void> startService(String currentUsername) async {
    try {
      // UDP Discovery
      _udpSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        udpPort,
      );
      _udpSocket?.broadcastEnabled = true;

      _udpSocket?.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          Datagram? dg = _udpSocket?.receive();
          if (dg != null) {
            final message = utf8.decode(dg.data);
            if (message.startsWith("SECURE_WALKIE_BEACON:")) {
              final peerName = message.split(":")[1];
              final peerIp = dg.address.address;

              if (peerName != currentUsername) {
                _discoveredPeers[peerIp] = NetworkPeer(
                  username: peerName,
                  ipAddress: peerIp,
                  lastSeen: DateTime.now(),
                );
                _peersController.add(_discoveredPeers.values.toList());
              }
            }
          }
        }
      });

      Timer.periodic(const Duration(seconds: 3), (timer) {
        final beaconData = utf8.encode("SECURE_WALKIE_BEACON:$currentUsername");
        _udpSocket?.send(
          beaconData,
          InternetAddress("255.255.255.255"),
          udpPort,
        );
      });

      // TCP Server for Incoming Data
      _tcpServer = await ServerSocket.bind(InternetAddress.anyIPv4, tcpPort);
      _tcpServer?.listen((Socket socket) {
        _handleIncomingSocket(socket);
      });
    } catch (e) {
      debugPrint("Network Service Error: $e");
    }
  }

  void _handleIncomingSocket(Socket socket) {
    List<int> bytes = [];

    socket.listen(
      (data) {
        bytes.addAll(data);
      },
      onDone: () async {
        try {
          final payloadStr = utf8.decode(bytes);
          final map = jsonDecode(payloadStr) as Map<String, dynamic>;

          String? localFilePath;

          // --- NEW: Rebuild the file from Base64 ---
          if (map['isFile'] == true && map['fileBase64'] != null) {
            List<int> fileBytes = base64Decode(map['fileBase64']);
            // Save to the system's temporary directory
            File tempFile = File(
              '${Directory.systemTemp.path}/${map['fileName']}',
            );
            await tempFile.writeAsBytes(fileBytes);
            localFilePath = tempFile.path;
          }

          final incomingMsg = Message(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            chatId: map['chatId'],
            text: map['text'] ?? '',
            timestamp:
                map['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
            isMine: false,
            isFile: map['isFile'] == true,
            fileName: map['fileName'],
            filePath: localFilePath, // Use the new local path
            fileSize: map['fileSize'],
          );

          await DatabaseService.saveMessage(incomingMsg);

          if (onMessageReceived != null) {
            onMessageReceived!();
          }
        } catch (e) {
          debugPrint("Failed to parse incoming payload: $e");
        } finally {
          socket.close();
        }
      },
    );
  }

  static Future<bool> sendMessagePayload(String targetIp, Message msg) async {
    try {
      final socket = await Socket.connect(
        targetIp,
        tcpPort,
        timeout: const Duration(seconds: 10),
      );

      String? fileBase64;

      // --- NEW: Convert file to Base64 text for transmission ---
      if (msg.isFile && msg.filePath != null) {
        File file = File(msg.filePath!);
        if (file.existsSync()) {
          List<int> fileBytes = await file.readAsBytes();
          fileBase64 = base64Encode(fileBytes);
        }
      }

      final map = {
        'chatId': msg.chatId,
        'text': msg.text,
        'timestamp': msg.timestamp,
        'isFile': msg.isFile,
        'fileName': msg.fileName,
        'fileSize': msg.fileSize,
        'fileBase64': fileBase64, // Send the encoded file data
      };

      socket.write(jsonEncode(map));
      await socket.flush();
      await socket.close();
      return true;
    } catch (e) {
      debugPrint("TCP Transfer Error to $targetIp: $e");
      return false;
    }
  }

  void stop() {
    _udpSocket?.close();
    _tcpServer?.close();
    _peersController.close();
  }
}
