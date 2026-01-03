// Stub file for Socket when running on web
// This file is used when dart:io is not available

class Socket {
  Socket._();
  
  static Future<Socket> connect(
    dynamic host,
    int port, {
    Duration? timeout,
  }) async {
    throw UnsupportedError('Socket.connect is not supported on web platform');
  }
  
  void add(List<int> data) {
    throw UnsupportedError('Socket is not supported on web platform');
  }
  
  Future<void> flush() async {
    throw UnsupportedError('Socket is not supported on web platform');
  }
  
  Future<void> close() async {
    throw UnsupportedError('Socket is not supported on web platform');
  }
}

