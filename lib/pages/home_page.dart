import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/entry.dart';
import 'entry_form_page.dart';
import 'quiz_page.dart';
import 'reader_page.dart';

class JournalPage extends StatefulWidget {
  const JournalPage({super.key});

  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  String? _lastPath;
  double? _lastLat;
  double? _lastLng;

  @override
  void initState() {
    super.initState();
    _loadLastCapture();
  }

  // Local cache (SharedPreferences): works offline and after a full restart.
  Future<void> _loadLastCapture() async {
    final p = await SharedPreferences.getInstance();
    var path = p.getString('last_image_path');
    if (path != null && !File(path).existsSync()) path = null;
    if (!mounted) return;
    setState(() {
      _lastPath = path;
      _lastLat = p.getDouble('last_lat');
      _lastLng = p.getDouble('last_lng');
    });
  }

  void _openForm([Entry? entry]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EntryFormPage(entry: entry)),
    ).then((_) => _loadLastCapture());
  }

  void _openPage(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _delete(Entry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete entry?'),
        content: Text('"${e.title}" will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FirebaseFirestore.instance
          .collection('entries')
          .doc(e.id)
          .delete()
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not delete right now. Check your connection.')));
      }
    }
  }

  Widget _lastCaptureCard() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _lastPath == null
                ? Container(
              width: 90,
              height: 90,
              color: cs.surface,
              child: const Icon(Icons.photo_camera_outlined, size: 36),
            )
                : Image.file(File(_lastPath!),
                width: 90, height: 90, fit: BoxFit.cover),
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
                    Expanded(
                      child: Text(_lastLat == null || _lastLng == null
                          ? 'No coordinates'
                          : '${_lastLat!.toStringAsFixed(5)}, ${_lastLng!.toStringAsFixed(5)}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final stream = FirebaseFirestore.instance
        .collection('entries')
        .where('uid', isEqualTo: user.uid)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Life'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                const Icon(Icons.person_outline),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(user.email ?? 'Signed in',
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
          _lastCaptureCard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openPage(const QuizPage()),
                    child: const Text('Quiz'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openPage(const ReaderPage()),
                    child: const Text('Reader'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                            'Could not load entries. Check your connection and try again.',
                            textAlign: TextAlign.center),
                      ));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final entries = snapshot.data!.docs.map(Entry.fromDoc).toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                if (entries.isEmpty) {
                  return const Center(
                      child: Text('No entries yet. Tap + to add one.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    final coords = (e.lat != null && e.lng != null)
                        ? '\n📍 ${e.lat!.toStringAsFixed(4)}, ${e.lng!.toStringAsFixed(4)}'
                        : '';
                    return Card(
                      child: ListTile(
                        leading: e.photoBase64 == null
                            ? const Icon(Icons.article_outlined, size: 40)
                            : ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            base64Decode(e.photoBase64!),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                        ),
                        title: Text(e.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${e.text}\n${e.timeLabel}$coords',
                            maxLines: 4, overflow: TextOverflow.ellipsis),
                        isThreeLine: true,
                        onTap: () => _openForm(e),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Delete',
                          onPressed: () => _delete(e),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}