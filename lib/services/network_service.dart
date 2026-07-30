import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/message.dart';
import 'database_service.dart';

class NetworkPeer {
  final String ipAddress;
  final String username;

  NetworkPeer({required this.ipAddress, required this.username});
}

class NetworkService {
  static ServerSocket? _serverSocket;
  static RawDatagramSocket? _udpSocket;
  static const int port = 45455;
  static const int udpPort = 45456;
  static Function? onMessageReceived;

  final _peersController = StreamController<List<NetworkPeer>>.broadcast();
  Stream<List<NetworkPeer>> get peersStream => _peersController.stream;

  final List<NetworkPeer> _discoveredPeers = [];
  Timer? _broadcastTimer;

  Future<void> startService(String username) async {
    await startServer();
    await _startUdpDiscovery(username);
  }

  static Future<void> startServer() async {
    try {
      if (_serverSocket != null) {
        await _serverSocket?.close();
      }

      _serverSocket = await ServerSocket.bind(
        InternetAddress.anyIPv4,
        port,
        shared: true,
      );
      debugPrint("NetworkService Server running on port $port");

      _serverSocket!.listen(
        (Socket clientSocket) {
          _handleIncomingConnection(clientSocket);
        },
        onError: (error) {
          debugPrint("Server Socket Error: $error");
        },
      );
    } catch (e) {
      debugPrint("Network Service Error: $e");
    }
  }

  Future<void> _startUdpDiscovery(String myUsername) async {
    try {
      _udpSocket?.close();
      _udpSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        udpPort,
        reuseAddress: true,
        reusePort: false,
      );
      _udpSocket?.broadcastEnabled = true;

      _udpSocket?.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          Datagram? dg = _udpSocket?.receive();
          if (dg != null) {
            String message = utf8.decode(dg.data);
            List<String> parts = message.split('|');
            if (parts.length >= 2 && parts[0] == "DISCOVER") {
              String peerUser = parts[1];
              String peerIp = dg.address.address;

              if (!_isLocalIp(peerIp)) {
                int existingIndex = _discoveredPeers.indexWhere(
                  (p) => p.ipAddress == peerIp,
                );
                if (existingIndex == -1) {
                  _discoveredPeers.add(
                    NetworkPeer(ipAddress: peerIp, username: peerUser),
                  );
                } else {
                  _discoveredPeers[existingIndex] = NetworkPeer(
                    ipAddress: peerIp,
                    username: peerUser,
                  );
                }
                _peersController.add(List.from(_discoveredPeers));
              }
            }
          }
        }
      });

      _broadcastTimer?.cancel();
      _broadcastTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        String pingMsg = "DISCOVER|$myUsername";
        List<int> data = utf8.encode(pingMsg);
        _udpSocket?.send(data, InternetAddress('255.255.255.255'), udpPort);
      });
    } catch (e) {
      debugPrint("UDP Discovery Error: $e");
    }
  }

  static bool _isLocalIp(String ip) {
    return ip == '127.0.0.1' || ip == '::1';
  }

  static Future<String> getLocalIpAddress() async {
    for (var interface in await NetworkInterface.list()) {
      for (var addr in interface.addresses) {
        if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
          return addr.address;
        }
      }
    }
    return '127.0.0.1';
  }

  static void _handleIncomingConnection(Socket socket) {
    final List<int> byteBuffer = [];

    // DEFENSIVE FIX: Capture the actual IP of the device sending the TCP packet
    final String actualSenderIp = socket.remoteAddress.address;

    socket.listen(
      (data) {
        byteBuffer.addAll(data);
      },
      onError: (error) {
        debugPrint("Client socket stream error: $error");
        socket.destroy();
      },
      onDone: () async {
        try {
          final String decodedString = utf8.decode(byteBuffer);
          final Map<String, dynamic> payload = jsonDecode(decodedString);

          String? savedFilePath = payload['filePath'];

          if (payload['isFile'] == true && payload['fileBytes'] != null) {
            try {
              final directory = Directory.systemTemp;
              final fileName = payload['fileName'] ?? 'received_file';
              final localFile = File('${directory.path}/$fileName');
              await localFile.writeAsBytes(base64Decode(payload['fileBytes']));
              savedFilePath = localFile.path;
            } catch (e) {
              debugPrint("Error saving received file locally: $e");
            }
          }

          final incomingMsg = Message(
            id:
                payload['id'] ??
                DateTime.now().millisecondsSinceEpoch.toString(),
            // FORCE the message into the chat belonging to the physical network sender
            chatId: actualSenderIp,
            text: payload['text'] ?? '',
            timestamp:
                payload['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
            isMine: false,
            isFile: payload['isFile'] ?? false,
            fileName: payload['fileName'],
            fileSize: payload['fileSize'],
            filePath: savedFilePath,
          );

          await DatabaseService.saveMessage(incomingMsg);

          if (onMessageReceived != null) {
            onMessageReceived!();
          }
        } catch (e) {
          debugPrint("Error parsing accumulated payload: $e");
        }
        socket.destroy();
      },
    );
  }

  static Future<bool> sendMessagePayload(
    String peerIp,
    Message message,
    String senderName,
  ) async {
    try {
      String cleanIp = _extractIp(peerIp);
      String myIp = await getLocalIpAddress();

      String? base64FileBytes;
      if (message.isFile && message.filePath != null) {
        final file = File(message.filePath!);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          base64FileBytes = base64Encode(bytes);
        }
      }

      final socket = await Socket.connect(
        cleanIp,
        port,
        timeout: const Duration(seconds: 5),
      );

      final payload = {
        'id': message.id,
        'chatId': myIp,
        'text': message.text,
        'timestamp': message.timestamp,
        'isFile': message.isFile,
        'fileName': message.fileName,
        'fileSize': message.fileSize,
        'fileBytes': base64FileBytes,
        'senderName': senderName,
      };

      socket.write(jsonEncode(payload));
      await socket.flush();

      await socket.close();
      socket.destroy();
      return true;
    } catch (e) {
      debugPrint("TCP Transfer Error to $peerIp: $e");
      return false;
    }
  }

  static String _extractIp(String rawInput) {
    RegExp ipRegex = RegExp(r'\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}\b');
    Match? match = ipRegex.firstMatch(rawInput);
    return match != null ? match.group(0)! : rawInput;
  }

  static void stopServer() {
    _serverSocket?.close();
    _udpSocket?.close();
    _serverSocket = null;
    _udpSocket = null;
  }
}
