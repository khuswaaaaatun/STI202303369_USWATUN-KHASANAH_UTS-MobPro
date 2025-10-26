import 'package:flutter/material.dart';
import 'models/journal_entry.dart';
import 'pages/add_note_page.dart';
import 'pages/home_page.dart';
import 'pages/gallery_page.dart';
import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const PersonalJournalApp());
}

class PersonalJournalApp extends StatelessWidget {
  const PersonalJournalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Personal Journal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFB39DDB)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF3E5F5),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFB39DDB),
          foregroundColor: Colors.white,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF9575CD),
          foregroundColor: Colors.white,
        ),
      ),
      home: const MainPage(),
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;
  List<JournalEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<File> get _localFile async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/notes.json');
  }

  Future<void> _save() async {
    final file = await _localFile;
    await file.writeAsString(jsonEncode(_entries.map((n) => n.toJson()).toList()));
  }

  Future<void> _load() async {
    try {
      final file = await _localFile;
      if (await file.exists()) {
        final content = await file.readAsString();
        final data = jsonDecode(content) as List;
        setState(() => _entries = data.map((e) => JournalEntry.fromJson(e)).toList());
      }
    } catch (e) {
      debugPrint('Error loading notes: $e');
    }
  }

  void _addOrUpdate(JournalEntry note) {
    setState(() {
      final idx = _entries.indexWhere((n) => n.id == note.id);
      if (idx >= 0) {
        _entries[idx] = note;
      } else {
        _entries.add(note);
      }
    });
    _save();
  }

  void _delete(String id) {
    setState(() => _entries.removeWhere((n) => n.id == id));
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        entries: _entries,
        onAdd: _addOrUpdate,    // <-- wajib ditambahkan supaya error hilang
        onEdit: _addOrUpdate,
        onDelete: _delete,
      ),
      const SizedBox(), // placeholder untuk tab Tambah
      GalleryPage(entries: _entries),
    ];

    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: pages[_currentIndex],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) {
          if (i == 1) {
            // Tab tengah = Add Note
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AddNotePage(onSave: _addOrUpdate),
              ),
            ).then((_) => _load());
          } else {
            setState(() => _currentIndex = i);
          }
        },
        backgroundColor: const Color(0xFFB39DDB),
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white70,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.add), label: 'Tambah'),
          BottomNavigationBarItem(icon: Icon(Icons.photo_library), label: 'Galeri'),
        ],
      ),
    );
  }
}
