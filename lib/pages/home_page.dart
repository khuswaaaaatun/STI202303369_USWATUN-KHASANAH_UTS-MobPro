import 'package:flutter/material.dart';
import '../models/journal_entry.dart';
import '../widgets/note_card.dart';
import 'add_note_page.dart';

class HomePage extends StatefulWidget {
  final List<JournalEntry> entries;
  final Function(JournalEntry) onEdit;
  final Function(String) onDelete;
  final Function(JournalEntry) onAdd;

  const HomePage({
    super.key,
    required this.entries,
    required this.onEdit,
    required this.onDelete,
    required this.onAdd,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    )..forward();

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addNew() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddNotePage(onSave: widget.onAdd),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: FadeTransition(
          opacity: _fade,
          child: widget.entries.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notes_rounded,
                          color: Colors.purple.shade300, size: 80),
                      const SizedBox(height: 12),
                      const Text(
                        'Belum ada catatan.\nTekan tombol + untuk menambah.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: widget.entries.length,
                  itemBuilder: (context, i) {
                    final n = widget.entries[i];
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      child: NoteCard(
                        key: ValueKey(n.id),
                        note: n,
                        onEdit: () => widget.onEdit(n),
                        onDelete: () => widget.onDelete(n.id),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
