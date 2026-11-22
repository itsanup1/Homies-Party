import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../bounce_vec2.dart';

/// Lightweight pure-Dart particle model representing a temporary visual particle.
class BounceParticle {
  BounceVec2 position;
  BounceVec2 velocity;
  final Color color;
  final double initialRadius;
  final double maxLife;
  double lifeRemaining;
  final double gravity;

  BounceParticle({
    required this.position,
    required this.velocity,
    required this.color,
    required this.initialRadius,
    required this.maxLife,
    this.gravity = 0.0,
  }) : lifeRemaining = maxLife;

  bool get isAlive => lifeRemaining > 0.0;

  double get progress => (1.0 - (lifeRemaining / maxLife)).clamp(0.0, 1.0);

  double get alpha => (lifeRemaining / maxLife).clamp(0.0, 1.0);

  double get currentRadius => (initialRadius * (1.0 - progress * 0.4)).clamp(0.5, initialRadius);

  void update(double dt) {
    if (!isAlive) return;
    velocity = BounceVec2(velocity.x, velocity.y + gravity * dt);
    position = position + velocity * dt;
    lifeRemaining -= dt;
  }
}

/// Particle system managing active particles with a fixed maximum pool size
/// to eliminate garbage collection pressure and prevent frame drops.
class BounceParticleSystem {
  static const int maxParticles = 60;
  final List<BounceParticle> _particles = [];
  final math.Random _random = math.Random(42);

  List<BounceParticle> get particles => List.unmodifiable(_particles);
  int get activeCount => _particles.length;

  void clear() {
    _particles.clear();
  }

  void update(double dt) {
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.update(dt);
      if (!p.isAlive) {
        _particles.removeAt(i);
      }
    }
  }

  void _addParticle(BounceParticle particle) {
    if (_particles.length >= maxParticles) {
      _particles.removeAt(0); // Evict oldest particle
    }
    _particles.add(particle);
  }

  /// Spawns soft dust puffs on landing impact with horizontal spread.
  void spawnDust(BounceVec2 pos, {int count = 6}) {
    for (int i = 0; i < count; i++) {
      final angle = math.pi + (_random.nextDouble() - 0.5) * 1.2;
      final speed = 35.0 + _random.nextDouble() * 55.0;
      final vx = math.cos(angle) * speed * (i.isEven ? 1.0 : -1.0);
      final vy = -15.0 - _random.nextDouble() * 30.0;
      final radius = 2.5 + _random.nextDouble() * 2.0;

      _addParticle(BounceParticle(
        position: BounceVec2(pos.x + (_random.nextDouble() - 0.5) * 12.0, pos.y),
        velocity: BounceVec2(vx, vy),
        color: const Color(0xFFFFF8E7),
        initialRadius: radius,
        maxLife: 0.28 + _random.nextDouble() * 0.12,
        gravity: 40.0,
      ));
    }
  }

  /// Spawns downward/lateral puffs on jump launch.
  void spawnJumpPuff(BounceVec2 pos, {int count = 5}) {
    for (int i = 0; i < count; i++) {
      final vx = (_random.nextDouble() - 0.5) * 80.0;
      final vy = 20.0 + _random.nextDouble() * 40.0;
      final radius = 2.0 + _random.nextDouble() * 2.2;

      _addParticle(BounceParticle(
        position: BounceVec2(pos.x + (_random.nextDouble() - 0.5) * 8.0, pos.y + 10.0),
        velocity: BounceVec2(vx, vy),
        color: const Color(0xFFE0E7FF),
        initialRadius: radius,
        maxLife: 0.22 + _random.nextDouble() * 0.08,
        gravity: 20.0,
      ));
    }
  }

  /// Spawns energetic, vibrant upward sparks when hitting a springboard.
  void spawnSpringboardSparks(BounceVec2 pos, {int count = 10}) {
    const colors = [
      Color(0xFFFF2A6D), // Candy
      Color(0xFFFFD166), // Golden Confetti
      Color(0xFF05FFA1), // Mint
    ];
    for (int i = 0; i < count; i++) {
      final angle = -math.pi / 2.0 + (_random.nextDouble() - 0.5) * 1.6;
      final speed = 120.0 + _random.nextDouble() * 150.0;
      final vx = math.cos(angle) * speed;
      final vy = math.sin(angle) * speed;
      final color = colors[i % colors.length];

      _addParticle(BounceParticle(
        position: BounceVec2(pos.x + (_random.nextDouble() - 0.5) * 16.0, pos.y + 4.0),
        velocity: BounceVec2(vx, vy),
        color: color,
        initialRadius: 2.8 + _random.nextDouble() * 1.8,
        maxLife: 0.40 + _random.nextDouble() * 0.15,
        gravity: 400.0,
      ));
    }
  }

  /// Spawns radial golden confetti starburst when picking up a collectible.
  void spawnStarSparkles(BounceVec2 pos, {int count = 12}) {
    const colors = [
      Color(0xFFFFD166), // Gold
      Color(0xFFFFF8E7), // Light Cream
      Color(0xFFFFE699), // Bright Spark
    ];
    for (int i = 0; i < count; i++) {
      final angle = (i * 2.0 * math.pi / count) + (_random.nextDouble() - 0.5) * 0.4;
      final speed = 80.0 + _random.nextDouble() * 90.0;
      final vx = math.cos(angle) * speed;
      final vy = math.sin(angle) * speed;
      final color = colors[i % colors.length];

      _addParticle(BounceParticle(
        position: pos,
        velocity: BounceVec2(vx, vy),
        color: color,
        initialRadius: 2.6 + _random.nextDouble() * 2.0,
        maxLife: 0.45 + _random.nextDouble() * 0.15,
        gravity: 120.0,
      ));
    }
  }

  /// Spawns crimson circular fragments bursting outward with gravity upon death/damage.
  void spawnDeathBurst(BounceVec2 pos, {int count = 14}) {
    const colors = [
      Color(0xFFFF5252), // Bright crimson
      Color(0xFFE51C23), // Deep red core
      Color(0xFFFF8A80), // Highlight red
      Color(0xFF140A2B), // Ink fragment
    ];
    for (int i = 0; i < count; i++) {
      final angle = (i * 2.0 * math.pi / count) + (_random.nextDouble() - 0.5) * 0.5;
      final speed = 140.0 + _random.nextDouble() * 180.0;
      final vx = math.cos(angle) * speed;
      final vy = math.sin(angle) * speed;
      final color = colors[i % colors.length];

      _addParticle(BounceParticle(
        position: pos,
        velocity: BounceVec2(vx, vy),
        color: color,
        initialRadius: 3.5 + _random.nextDouble() * 2.5,
        maxLife: 0.60 + _random.nextDouble() * 0.20,
        gravity: 650.0,
      ));
    }
  }
}
