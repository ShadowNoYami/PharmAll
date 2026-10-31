import 'dart:math';

/// Имитация HTTP-клиента: случайная сетевая задержка + выполнение обработчика.
class MockApiClient {
  MockApiClient({Random? random, this.latencyFactor = 1.0}) : _random = random ?? Random();

  final Random _random;

  /// 0 — без задержек (для тестов), 1 — реалистичная задержка.
  final double latencyFactor;

  Future<T> call<T>(T Function() handler, {int minMs = 350, int maxMs = 900}) async {
    if (latencyFactor > 0) {
      final ms = minMs + _random.nextInt(max(1, maxMs - minMs));
      await Future<void>.delayed(Duration(milliseconds: (ms * latencyFactor).round()));
    }
    return handler();
  }
}
