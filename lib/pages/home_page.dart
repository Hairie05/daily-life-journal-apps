import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/entry.dart';
import 'history_page.dart';

class JournalPage extends StatefulWidget {
  const JournalPage({super.key});

  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  final _controller = TextEditingController();
  String? _imagePath;
  double? _lat;
  double? _lng;
  String? _locationMessage;
  bool _canOpenSettings = false;
  bool _busy = false;
  List<Entry> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ---------- Local caching (SharedPreferences) ----------

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('entries');
    var path = p.getString('last_image_path');
    if (path != null && !File(path).existsSync()) path = null;
    if (!mounted) return;
    setState(() {
      _imagePath = path;
      _lat = p.getDouble('last_lat');
      _lng = p.getDouble('last_lng');
      if (raw != null) {
        _entries = (jsonDecode(raw) as List)
            .map((e) => Entry.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    });
  }

  Future<void> _saveEntry() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      _snack('Write something first.');
      return;
    }
    final entry = Entry(
      text: text,
      time: DateTime.now().toString().substring(0, 16),
      imagePath: _imagePath,
      lat: _lat,
      lng: _lng,
    );
    final list = [entry, ..._entries];
    final p = await SharedPreferences.getInstance();
    await p.setString('entries', jsonEncode(list.map((e) => e.toJson()).toList()));
    if (!mounted) return;
    setState(() {
      _entries = list;
      _controller.clear();
    });
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear all data?'),
        content: const Text('This deletes all entries and photos.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    final paths = {..._entries.map((e) => e.imagePath), _imagePath}.whereType<String>();
    for (final path in paths) {
      final f = File(path);
      if (f.existsSync()) await f.delete();
    }
    final p = await SharedPreferences.getInstance();
    await p.clear();
    if (!mounted) return;
    setState(() {
      _entries = [];
      _imagePath = null;
      _lat = null;
      _lng = null;
      _locationMessage = null;
      _canOpenSettings = false;
    });
  }

  // ---------- Sensors: camera + GPS ----------

  Future<void> _capture() async {
    setState(() => _busy = true);
    try {
      final cam = await Permission.camera.request();
      if (!cam.isGranted) {
        _snack('Camera permission is needed to take a photo.',
            settings: cam.isPermanentlyDenied);
        return;
      }
      final shot = await ImagePicker()
          .pickImage(source: ImageSource.camera, imageQuality: 80);
      if (shot == null) return;

      // Copy to permanent storage so the file survives app restarts.
      final dir = await getApplicationDocumentsDirectory();
      final saved = await File(shot.path).copy(
          '${dir.path}/photo_${DateTime.now().millisecondsSinceEpoch}.jpg');

      await _fetchLocation();

      // Cache locally before anything is pushed to the cloud.
      final p = await SharedPreferences.getInstance();
      await p.setString('last_image_path', saved.path);
      if (_lat != null && _lng != null) {
        await p.setDouble('last_lat', _lat!);
        await p.setDouble('last_lng', _lng!);
      } else {
        await p.remove('last_lat');
        await p.remove('last_lng');
      }
      if (mounted) setState(() => _imagePath = saved.path);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Never throws: if location is denied the photo is still kept.
  Future<void> _fetchLocation() async {
    _lat = null;
    _lng = null;
    _locationMessage = null;
    _canOpenSettings = false;

    if (!await Geolocator.isLocationServiceEnabled()) {
      _locationMessage = 'Location is turned off on this device.';
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      _locationMessage = 'Location permission denied. Photo saved without coordinates.';
      return;
    }
    if (perm == LocationPermission.deniedForever) {
      _locationMessage = 'Location permission is permanently denied. Enable it in Settings.';
      _canOpenSettings = true;
      return;
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      _lat = pos.latitude;
      _lng = pos.longitude;
    } catch (_) {
      _locationMessage = 'Could not get a GPS fix. Try again.';
    }
  }

  void _snack(String msg, {bool settings = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      action: settings
          ? SnackBarAction(label: 'Settings', onPressed: openAppSettings)
          : null,
    ));
  }

  String? get _coords => (_lat == null || _lng == null)
      ? null
      : '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}';

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lovely Daily Life'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear all data',
            onPressed: _clearAll,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _lastCaptureCard(),
            if (_locationMessage != null) _banner(),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'How was your day?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _busy ? null : _capture,
                    child: Text(_busy ? 'Please wait...' : 'Take Photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saveEntry,
                    child: const Text('Save Entry'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => HistoryPage(entries: _entries)),
              ),
              child: Text('View Entries (${_entries.length})'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lastCaptureCard() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _imagePath == null
                ? Container(
              width: 110,
              height: 110,
              color: cs.surface,
              child: const Icon(Icons.photo_camera_outlined, size: 40),
            )
                : Image.file(File(_imagePath!),
                width: 110, height: 110, fit: BoxFit.cover),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Last capture',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 18),
                    const SizedBox(width: 4),
                    Expanded(child: Text(_coords ?? 'No coordinates')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber, color: Colors.deepOrange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_locationMessage!,
                style: const TextStyle(color: Colors.black87)),
          ),
          if (_canOpenSettings)
            TextButton(
              onPressed: Geolocator.openAppSettings,
              child: const Text('Settings'),
            ),
        ],
      ),
    );
  }
}