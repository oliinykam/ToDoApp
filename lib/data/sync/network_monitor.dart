import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Service for monitoring device network connectivity changes.
class NetworkMonitor {
  final Connectivity _connectivity;
  final StreamController<bool> _statusController = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  NetworkMonitor({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _init();
  }

  void _init() {
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final isOnline = _isOnline(results);
      _statusController.add(isOnline);
    });
  }

  /// Check whether the device currently has an active network connection.
  Future<bool> get isConnected async {
    final results = await _connectivity.checkConnectivity();
    return _isOnline(results);
  }

  /// Reactive stream of connectivity status (true = online, false = offline).
  Stream<bool> get onConnectivityChanged => _statusController.stream;

  bool _isOnline(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  void dispose() {
    _subscription?.cancel();
    _statusController.close();
  }
}
