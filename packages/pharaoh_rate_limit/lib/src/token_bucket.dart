import 'dart:math';

import 'rate_limiter.dart';

/// Token bucket rate limiter implementation
///
/// Uses the token bucket algorithm where tokens are added to a bucket
/// at a fixed rate and requests consume tokens from the bucket.
class TokenBucketRateLimiter implements RateLimiter {
  final int _capacity;
  final int _refillRate;
  final Duration _refillInterval;
  final Map<String, _TokenBucket> _buckets = {};
  int _accessCount = 0;

  TokenBucketRateLimiter({
    required int capacity,
    required int refillRate,
    Duration refillInterval = const Duration(seconds: 1),
  })  : _capacity = capacity,
        _refillRate = refillRate,
        _refillInterval = refillInterval {
    if (capacity <= 0 || refillRate <= 0 || refillInterval <= Duration.zero) {
      throw ArgumentError(
          'Capacity, refill rate, and interval must be positive');
    }
  }

  @override
  bool allowRequest(String key) {
    final bucket = _getBucket(key);
    return bucket.consume();
  }

  @override
  int getRemainingRequests(String key) {
    final bucket = _getBucket(key);
    return bucket.tokens;
  }

  @override
  DateTime? getResetTime(String key) {
    final bucket = _getBucket(key);
    if (bucket.tokens >= _capacity) return null;

    final tokensNeeded = _capacity - bucket.tokens;
    final timeToRefill = Duration(
        microseconds:
            (_refillInterval.inMicroseconds * tokensNeeded / _refillRate)
                .round());

    return bucket.lastRefill.add(timeToRefill);
  }

  @override
  void cleanup() {
    final now = DateTime.now();
    final refillPeriods = (_capacity / _refillRate).ceil();
    final fullRefillTime =
        Duration(microseconds: _refillInterval.inMicroseconds * refillPeriods);
    final idleTime = fullRefillTime > const Duration(hours: 1)
        ? fullRefillTime
        : const Duration(hours: 1);
    final cutoff = now.subtract(idleTime);

    _buckets.removeWhere((key, bucket) => bucket.lastAccess.isBefore(cutoff));
  }

  _TokenBucket _getBucket(String key) {
    if (++_accessCount >= 256) {
      cleanup();
      _accessCount = 0;
    }
    final bucket = _buckets[key];
    if (bucket == null) {
      return _buckets[key] =
          _TokenBucket(_capacity, _refillRate, _refillInterval);
    }

    bucket.lastAccess = DateTime.now();
    bucket._refill();
    return bucket;
  }
}

class _TokenBucket {
  final int capacity;
  final int refillRate;
  final Duration refillInterval;

  int tokens;
  DateTime lastRefill;
  DateTime lastAccess;

  _TokenBucket(this.capacity, this.refillRate, this.refillInterval)
      : tokens = capacity,
        lastRefill = DateTime.now(),
        lastAccess = DateTime.now();

  bool consume() {
    _refill();
    if (tokens > 0) {
      tokens--;
      return true;
    }
    return false;
  }

  void _refill() {
    final now = DateTime.now();
    final timeSinceLastRefill = now.difference(lastRefill);

    if (timeSinceLastRefill >= refillInterval) {
      final intervalsElapsed =
          timeSinceLastRefill.inMicroseconds / refillInterval.inMicroseconds;
      final tokensToAdd = (intervalsElapsed * refillRate).floor();

      tokens = min(capacity, tokens + tokensToAdd);
      lastRefill = now;
    }
  }
}
