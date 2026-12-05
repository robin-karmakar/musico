import 'package:flutter/material.dart';

class Mood {
  const Mood(this.name, this.icon, this.query, this.color);

  final String name;
  final IconData icon;
  final String query;
  final Color color;
}

const moods = <Mood>[
  Mood('Energise', Icons.bolt_rounded, 'energetic upbeat songs', Color(0xFFFF7043)),
  Mood('Relax', Icons.spa_rounded, 'relaxing songs', Color(0xFF26A69A)),
  Mood('Work out', Icons.fitness_center_rounded, 'workout gym songs', Color(0xFFD32F2F)),
  Mood('Commute', Icons.directions_bus_rounded, 'road trip songs', Color(0xFF1E88E5)),
  Mood('Party', Icons.celebration_rounded, 'party dance songs', Color(0xFF8E24AA)),
  Mood('Focus', Icons.psychology_rounded, 'focus study music', Color(0xFF5C6BC0)),
  Mood('Romance', Icons.favorite_rounded, 'romantic love songs', Color(0xFFEC407A)),
  Mood('Sad', Icons.sentiment_dissatisfied_rounded, 'sad songs', Color(0xFF607D8B)),
  Mood('Bangla', Icons.language_rounded, 'bangla songs', Color(0xFF43A047)),
  Mood('Hindi', Icons.language_rounded, 'hindi songs', Color(0xFFFFA000)),
];