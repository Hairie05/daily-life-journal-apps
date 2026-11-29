class Entry {
  final String text;
  final String time;
  final String? imagePath;
  final double? lat;
  final double? lng;

  Entry({
    required this.text,
    required this.time,
    this.imagePath,
    this.lat,
    this.lng,
  });

  Map<String, dynamic> toJson() => {
    'text': text,
    'time': time,
    'imagePath': imagePath,
    'lat': lat,
    'lng': lng,
  };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    text: j['text'] as String,
    time: j['time'] as String,
    imagePath: j['imagePath'] as String?,
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
  );
}