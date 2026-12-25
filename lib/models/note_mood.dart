import 'package:flutter/material.dart';

/// A mood / emoji tag that can be attached to a note.
class MoodItem {
  final String emoji;
  final String label;
  final Color glowColor;

  const MoodItem({
    required this.emoji,
    required this.label,
    required this.glowColor,
  });
}

const List<MoodItem> kNoteMoods = [
  MoodItem(emoji: '📝', label: 'Note', glowColor: Colors.grey),
  MoodItem(emoji: '😊', label: 'Happy', glowColor: Colors.amber),
  MoodItem(emoji: '🚀', label: 'Productive', glowColor: Colors.blue),
  MoodItem(emoji: '🌌', label: 'Peaceful', glowColor: Colors.purple),
  MoodItem(emoji: '😔', label: 'Sad', glowColor: Colors.teal),
  MoodItem(emoji: '🔥', label: 'Energized', glowColor: Colors.deepOrange),
  MoodItem(emoji: '💤', label: 'Tired', glowColor: Colors.blueGrey),
  MoodItem(emoji: '🎉', label: 'Excited', glowColor: Colors.pink),
  MoodItem(emoji: '🧠', label: 'Focused', glowColor: Colors.indigo),
  MoodItem(emoji: '🌳', label: 'Grateful', glowColor: Colors.green),
  MoodItem(emoji: '❤️', label: 'Loved', glowColor: Colors.red),
];
