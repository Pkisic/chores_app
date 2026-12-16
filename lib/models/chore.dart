/// A single chore definition (template, not an instance).
class Chore {
  final String id;
  final String name;
  final String color; // hex, e.g. '#FF6B6B'
  final String icon; // Material icon name key
  final int durationEstimate; // minutes
  final int points; // 0..100, earned per completion
  final bool repeatable; // a done schedule item can be started again

  const Chore({
    required this.id,
    required this.name,
    required this.color,
    required this.icon,
    required this.durationEstimate,
    this.points = 0,
    this.repeatable = false,
  });

  factory Chore.fromJson(Map<String, dynamic> json, String docId) {
    return Chore(
      id: docId,
      name: json['name'] as String,
      color: json['color'] as String,
      icon: json['icon'] as String,
      durationEstimate: json['duration_estimate'] as int,
      points: json['points'] as int? ?? 0,
      repeatable: json['repeatable'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'color': color,
        'icon': icon,
        'duration_estimate': durationEstimate,
        'points': points,
        'repeatable': repeatable,
      };

  Chore copyWith({
    String? id,
    String? name,
    String? color,
    String? icon,
    int? durationEstimate,
    int? points,
    bool? repeatable,
  }) {
    return Chore(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      durationEstimate: durationEstimate ?? this.durationEstimate,
      points: points ?? this.points,
      repeatable: repeatable ?? this.repeatable,
    );
  }
}
