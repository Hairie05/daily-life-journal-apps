import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/entry.dart';

/// Used for both Create (entry == null) and Update (entry != null).
class EntryFormPage extends StatefulWidget {
  final Entry? entry;
  const EntryFormPage({super.key, this.entry});

  @override
  State<EntryFormPage> createState() => _EntryFormPageState();
}

class _EntryFormPageState extends State<EntryFormPage> {
  late final _title = TextEditingController(text: widget.entry?.title);
  late final _text = TextEditingController(text: widget.entry?.text);

  String? _photoB64;
  double? _lat;
  double? _lng;
  String? _locationMessage;
  bool _canOpenSettings = false;

  bool _saving = false;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    if (e != null) {
      _photoB64 = e.photoBase64;
      _lat = e.lat;
      _lng = e.lng;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  // ---------- Sensors: camera + GPS ----------

  Future<void> _capture() async {
    setState(() => _capturing = true);
    try {
      final cam = await Permission.camera.request();
      if (!cam.isGranted) {
        _snack('Camera permission is needed to take a photo.',
            settings: cam.isPermanentlyDenied);
        return;
      }
      final shot = await ImagePicker().pickImage(
          source: ImageSource.camera, imageQuality: 50, maxWidth: 800);
      if (shot == null) return;

      final Uint8List bytes = await shot.readAsBytes();
      if (bytes.length > 700000) {
        _snack('Photo is too large. Please try again.');
        return;
      }

      // Keep a copy on the device for the offline "Last capture" cache.
      final dir = await getApplicationDocumentsDirectory();
      final saved = await File(shot.path).copy(
          '${dir.path}/photo_${DateTime.now().millisecondsSinceEpoch}.jpg');

      await _fetchLocation();

      final p = await SharedPreferences.getInstance();
      await p.setString('last_image_path', saved.path);
      if (_lat != null && _lng != null) {
        await p.setDouble('last_lat', _lat!);
        await p.setDouble('last_lng', _lng!);
      } else {
        await p.remove('last_lat');
        await p.remove('last_lng');
      }
      if (mounted) setState(() => _photoB64 = base64Encode(bytes));
    } finally {
      if (mounted) setState(() => _capturing = false);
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
      _locationMessage =
      'Location permission denied. Photo saved without coordinates.';
      return;
    }
    if (perm == LocationPermission.deniedForever) {
      _locationMessage =
      'Location permission is permanently denied. Enable it in Settings.';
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

  // ---------- Firestore: Create / Update ----------

  Future<void> _save() async {
    final title = _title.text.trim();
    final text = _text.text.trim();
    if (title.isEmpty || text.isEmpty) {
      setState(() => _error = 'Please fill in both the title and the entry.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final col = FirebaseFirestore.instance.collection('entries');
      final data = <String, dynamic>{
        'title': title,
        'text': text,
        'photoBase64': _photoB64,
        'lat': _lat,
        'lng': _lng,
      };
      if (widget.entry == null) {
        await col.add({
          ...data,
          'uid': FirebaseAuth.instance.currentUser!.uid,
          'createdAt': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 10));
      } else {
        await col
            .doc(widget.entry!.id)
            .update(data)
            .timeout(const Duration(seconds: 10));
      }
      if (mounted) Navigator.pop(context);
    } on TimeoutException {
      if (mounted) {
        setState(() => _error =
        'Network is slow or offline. Your change will sync when you are back online.');
      }
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = 'Could not save (${e.code}).');
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final editing = widget.entry != null;
    final busy = _saving || _capturing;
    return Scaffold(
      appBar: AppBar(
          title: Text(editing ? 'Edit Entry' : 'New Entry'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                  labelText: 'Title', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              maxLines: 5,
              decoration: const InputDecoration(
                  labelText: 'How was your day?',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            if (_photoB64 != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(base64Decode(_photoB64!),
                    height: 200, fit: BoxFit.cover, gaplessPlayback: true),
              ),
            if (_lat != null && _lng != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, size: 18),
                    const SizedBox(width: 4),
                    Text('${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'),
                  ],
                ),
              ),
            if (_locationMessage != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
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
              ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: busy ? null : _capture,
              child: Text(_capturing
                  ? 'Please wait...'
                  : (_photoB64 == null ? 'Take Photo' : 'Retake Photo')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 12),
            if (_saving)
              const Center(child: CircularProgressIndicator())
            else
              ElevatedButton(
                onPressed: busy ? null : _save,
                child: Text(editing ? 'Update' : 'Save Entry'),
              ),
          ],
        ),
      ),
    );
  }
}
