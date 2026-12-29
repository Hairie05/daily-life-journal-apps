import 'package:cloud_firestore/cloud_firestore.dart';

class Entry {
  final String id;
  final String title;
  final String text;
  final DateTime createdAt;
  final String? photoBase64;
  final double? lat;
  final double? lng;

  Entry({
    required this.id,
    required this.title,
    required this.text,
    required this.createdAt,
    this.photoBase64,
    this.lat,
    this.lng,
  });

  factory Entry.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final ts = d['createdAt'];
    return Entry(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      text: (d['text'] as String?) ?? '',
      // createdAt is null for a moment while the server timestamp is pending.
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      photoBase64: d['photoBase64'] as String?,
      lat: (d['lat'] as num?)?.toDouble(),
      lng: (d['lng'] as num?)?.toDouble(),
    );
  }

  String get timeLabel => createdAt.toString().substring(0, 16);
}
