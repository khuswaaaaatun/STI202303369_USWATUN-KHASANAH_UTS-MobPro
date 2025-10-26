// pages/gallery_page.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/journal_entry.dart';
import 'package:image_picker/image_picker.dart';

class GalleryPage extends StatefulWidget {
  final List<JournalEntry> entries;
  const GalleryPage({super.key, required this.entries});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryItem {
  final Uint8List bytes;
  final String? entryId; // non-null kalau sumber dari JournalEntry
  final int timestamp; // millisecondsSinceEpoch
  final bool isManual; // true kalau ditambahkan manual ke gallery

  _GalleryItem({
    required this.bytes,
    this.entryId,
    required this.timestamp,
    required this.isManual,
  });
}

class _GalleryPageState extends State<GalleryPage> {
  final List<_GalleryItem> _items = [];
  bool _loading = true;

  // keys di SharedPreferences
  static const _kManualKey = 'gallery_images'; // menyimpan list of JSON {b64, ts}
  static const _kHiddenEntriesKey = 'gallery_hidden_entries'; // list of entry ids yang disembunyikan

  @override
  void initState() {
    super.initState();
    _reloadAll();
  }

  Future<void> _reloadAll() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();

    // load manual images
    final manualRaw = prefs.getStringList(_kManualKey) ?? [];
    final manualItems = <_GalleryItem>[];
    for (final s in manualRaw) {
      try {
        // support migration: s bisa berupa raw base64 string atau json encoded
        if (s.trim().startsWith('{')) {
          final m = jsonDecode(s);
          final String b64 = m['b64'] ?? '';
          final int ts = m['ts'] ?? DateTime.now().millisecondsSinceEpoch;
          final bytes = base64Decode(b64);
          manualItems.add(_GalleryItem(bytes: bytes, entryId: null, timestamp: ts, isManual: true));
        } else {
          final bytes = base64Decode(s);
          manualItems.add(_GalleryItem(bytes: bytes, entryId: null, timestamp: DateTime.now().millisecondsSinceEpoch, isManual: true));
        }
      } catch (_) {
        // skip invalid
      }
    }

    // load hidden entry ids
    final hidden = prefs.getStringList(_kHiddenEntriesKey) ?? [];

    // load images from entries (JournalEntry.imageData)
    final entryItems = <_GalleryItem>[];
    for (final entry in widget.entries) {
      if (entry.imageData != null && entry.imageData!.isNotEmpty) {
        // skip if hidden
        if (hidden.contains(entry.id)) continue;
        try {
          final raw = entry.imageData!;
          final b64part = raw.contains(',') ? raw.split(',').last : raw;
          final bytes = base64Decode(b64part);
          // attempt to parse entry.id as timestamp; fallback to now
          int ts;
          final parsed = int.tryParse(entry.id);
          if (parsed != null && parsed > 1000000000) {
            ts = parsed; // your id is milliseconds
          } else {
            // fallback: try convert using entry.date/time if helpful (not necessary)
            ts = DateTime.now().millisecondsSinceEpoch;
          }
          entryItems.add(_GalleryItem(bytes: bytes, entryId: entry.id, timestamp: ts, isManual: false));
        } catch (_) {
          // skip invalid
        }
      }
    }

    // combine both lists, prefer newest first
    final combined = [...manualItems, ...entryItems];
    combined.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    setState(() {
      _items
        ..clear()
        ..addAll(combined);
      _loading = false;
    });
  }

  Future<void> _saveManualImages(List<_GalleryItem> manualList) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = manualList.map((m) {
      final b64 = base64Encode(m.bytes);
      final map = {'b64': b64, 'ts': m.timestamp};
      return jsonEncode(map);
    }).toList();
    await prefs.setStringList(_kManualKey, encoded);
  }

  Future<List<_GalleryItem>> _loadManualRaw() async {
    final prefs = await SharedPreferences.getInstance();
    final manualRaw = prefs.getStringList(_kManualKey) ?? [];
    final manualItems = <_GalleryItem>[];
    for (final s in manualRaw) {
      try {
        if (s.trim().startsWith('{')) {
          final m = jsonDecode(s);
          final String b64 = m['b64'] ?? '';
          final int ts = m['ts'] ?? DateTime.now().millisecondsSinceEpoch;
          final bytes = base64Decode(b64);
          manualItems.add(_GalleryItem(bytes: bytes, entryId: null, timestamp: ts, isManual: true));
        } else {
          final bytes = base64Decode(s);
          manualItems.add(_GalleryItem(bytes: bytes, entryId: null, timestamp: DateTime.now().millisecondsSinceEpoch, isManual: true));
        }
      } catch (_) {}
    }
    return manualItems;
  }

  Future<void> _saveHiddenEntryIds(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kHiddenEntriesKey, ids);
  }

  Future<List<String>> _loadHiddenEntryIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kHiddenEntriesKey) ?? [];
  }

  // add manual image (user taps +)
  Future<void> _pickManualImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 80);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ts = DateTime.now().millisecondsSinceEpoch;

      // save manual list
      final manualList = await _loadManualRaw();
      manualList.insert(0, _GalleryItem(bytes: bytes, entryId: null, timestamp: ts, isManual: true));
      await _saveManualImages(manualList);

      await _reloadAll();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gambar berhasil ditambahkan ke galeri')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menambahkan gambar: $e')));
    }
  }

  // delete from gallery: if manual -> remove from manual list; if entry -> mark hidden (does not delete note)
  Future<void> _deleteAtIndex(int globalIndex) async {
    if (globalIndex < 0 || globalIndex >= _items.length) return;
    final target = _items[globalIndex];

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus gambar?'),
        content: const Text('Gambar akan dihapus dari galeri. Catatan yang memakai gambar tidak akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );

    if (confirm != true) return;

    if (target.isManual) {
      // remove from manual storage
      final manualList = await _loadManualRaw();
      // find by bytes match
      final idx = manualList.indexWhere((m) => listEquals(m.bytes, target.bytes) && m.timestamp == target.timestamp);
      if (idx != -1) {
        manualList.removeAt(idx);
        await _saveManualImages(manualList);
      }
    } else {
      // mark entry id hidden in prefs
      final hidden = await _loadHiddenEntryIds();
      if (!hidden.contains(target.entryId!)) {
        hidden.add(target.entryId!);
        await _saveHiddenEntryIds(hidden);
      }
    }

    await _reloadAll();
  }

  // open fullscreen viewer
  void _openFullScreen(int initialIndex) {
    Navigator.of(context).push(PageRouteBuilder(
      pageBuilder: (context, anim, sec) {
        return FadeTransition(
          opacity: anim,
          child: _FullscreenViewer(
            items: List<_GalleryItem>.from(_items),
            initialIndex: initialIndex,
            onDelete: (i) async {
              // when fullscreen requests delete, perform deletion and pop viewer
              await _deleteAtIndex(i);
            },
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 260),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3FA),
      appBar: AppBar(
        title: const Text('Galeri'),
        elevation: 2,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _reloadAll),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('Belum ada gambar.\nTambah dari Catatan atau klik tombol +', textAlign: TextAlign.center))
              : RefreshIndicator(
                  onRefresh: _reloadAll,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1,
                    ),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return GestureDetector(
                        onTap: () => _openFullScreen(index),
                        child: Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.hardEdge,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.memory(item.bytes, fit: BoxFit.cover),
                              Positioned(
                                right: 8,
                                top: 8,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () => _deleteAtIndex(index),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(20)),
                                    child: Icon(Icons.delete, color: Colors.white, size: 18),
                                  ),
                                ),
                              ),
                              if (!item.isManual && item.entryId != null)
                                Positioned(
                                  left: 8,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(6)),
                                    child: const Text('Dari Catatan', style: TextStyle(color: Colors.white, fontSize: 11)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _pickManualImage,
        child: const Icon(Icons.add_a_photo),
      ),
    );
  }
}

/// Fullscreen viewer with swipe + pinch zoom + delete action
class _FullscreenViewer extends StatefulWidget {
  final List<_GalleryItem> items;
  final int initialIndex;
  final Future<void> Function(int index) onDelete;

  const _FullscreenViewer({required this.items, required this.initialIndex, required this.onDelete});

  @override
  State<_FullscreenViewer> createState() => _FullscreenViewerState();
}

class _FullscreenViewerState extends State<_FullscreenViewer> {
  late PageController _pageController;
  late int _currentIndex;
  bool _showAppBar = true;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus gambar?'),
        content: const Text('Gambar akan dihapus dari galeri. Catatan yang memakai gambar tidak akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed == true) {
      // call parent onDelete with current index
      await widget.onDelete(_currentIndex);
      // after deletion, pop viewer (parent will refresh)
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _showAppBar
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              actions: [
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: _confirmDelete),
              ],
            )
          : null,
      body: GestureDetector(
        onTap: () => setState(() => _showAppBar = !_showAppBar),
        child: PageView.builder(
          controller: _pageController,
          itemCount: widget.items.length,
          onPageChanged: (i) => setState(() => _currentIndex = i),
          itemBuilder: (context, i) {
            final bytes = widget.items[i].bytes;
            return Center(
              child: InteractiveViewer(
                panEnabled: true,
                scaleEnabled: true,
                minScale: 1.0,
                maxScale: 4.0,
                child: Image.memory(bytes),
              ),
            );
          },
        ),
      ),
    );
  }
}
