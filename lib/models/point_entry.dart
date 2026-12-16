import 'package:cloud_firestore/cloud_firestore.dart';

enum PointSource { item, extra }

/// One earning. Item entries use the id `item_<itemId>`, so completing again
/// overwrites and undo is a delete by id; extras get an auto id.
class PointEntry {
  final String id;
  final String personId;
  final int points; // what the chore was worth then
  final String choreId;
  final String choreName; // snapshot, survives the chore being deleted
  final PointSource source;
  final String? itemId; // item only
  final String? weekId; // item only
  final DateTime at;

  const PointEntry({
    required this.id,
    required this.personId,
    required this.points,
    required this.choreId,
    required this.choreName,
    required this.source,
    this.itemId,
    this.weekId,
    required this.at,
  });

  static String itemDocId(String itemId) => 'item_$itemId';

  factory PointEntry.fromJson(Map<String, dynamic> json, String docId) {
    return PointEntry(
      id: docId,
      personId: json['person_id'] as String,
      points: json['points'] as int,
      choreId: json['chore_id'] as String,
      choreName: json['chore_name'] as String,
      source: PointSource.values.byName(json['source'] as String),
      itemId: json['item_id'] as String?,
      weekId: json['week_id'] as String?,
      at: (json['at'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
    'person_id': personId,
    'points': points,
    'chore_id': choreId,
    'chore_name': choreName,
    'source': source.name,
    if (itemId != null) 'item_id': itemId,
    if (weekId != null) 'week_id': weekId,
    'at': Timestamp.fromDate(at),
  };
}
