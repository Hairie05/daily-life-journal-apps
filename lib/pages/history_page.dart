import 'dart:io';

import 'package:flutter/material.dart';

import '../models/entry.dart';
import 'detail_page.dart';

// ---------- Page 2: history list ----------

class HistoryPage extends StatelessWidget {
  final List<Entry> entries;
  const HistoryPage({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Entries'), centerTitle: true),
      body: entries.isEmpty
          ? const Center(child: Text('No entries yet.'))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final e = entries[i];
          final hasImage =
              e.imagePath != null && File(e.imagePath!).existsSync();
          return Card(
            child: ListTile(
              leading: hasImage
                  ? Image.file(File(e.imagePath!),
                  width: 56, height: 56, fit: BoxFit.cover)
                  : const Icon(Icons.article_outlined, size: 40),
              title: Text(e.text, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(e.time),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => DetailPage(entry: e)),
              ),
            ),
          );
        },
      ),
    );
  }
}