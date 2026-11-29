import 'dart:io';

import 'package:flutter/material.dart';

import '../models/entry.dart';

// ---------- Page 3: entry detail ----------

class DetailPage extends StatelessWidget {
  final Entry entry;
  const DetailPage({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final path = entry.imagePath;
    final hasImage = path != null && File(path).existsSync();
    return Scaffold(
      appBar: AppBar(title: const Text('Entry'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(path),
                    width: double.infinity, height: 300, fit: BoxFit.cover),
              ),
            const SizedBox(height: 16),
            Text(entry.time, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(entry.text, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.location_on, size: 18),
                const SizedBox(width: 4),
                Text(entry.lat != null && entry.lng != null
                    ? '${entry.lat!.toStringAsFixed(5)}, ${entry.lng!.toStringAsFixed(5)}'
                    : 'No coordinates'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}