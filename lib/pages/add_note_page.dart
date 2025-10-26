import 'dart:html' as html; // khusus web
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/journal_entry.dart';

class AddNotePage extends StatefulWidget {
  final JournalEntry? initial;
  final Function(JournalEntry) onSave;

  const AddNotePage({super.key, this.initial, required this.onSave});

  @override
  State<AddNotePage> createState() => _AddNotePageState();
}

class _AddNotePageState extends State<AddNotePage> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String? _imageData; // base64 image

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _title.text = widget.initial!.title;
      _desc.text = widget.initial!.description;
      _selectedDate = DateFormat('yyyy-MM-dd').parse(widget.initial!.date);
      final parts = widget.initial!.time.split(':');
      _selectedTime = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      _imageData = widget.initial!.imageData;
    }
  }

  Future<void> _pickImageWeb() async {
    final input = html.FileUploadInputElement()..accept = 'image/*';
    input.click();
    input.onChange.listen((event) {
      final file = input.files?.first;
      if (file != null) {
        final reader = html.FileReader();
        reader.readAsDataUrl(file);
        reader.onLoadEnd.listen((e) {
          setState(() {
            _imageData = reader.result as String?;
          });
        });
      }
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _selectedDate = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _selectedTime);
    if (t != null) setState(() => _selectedTime = t);
  }

  void _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Judul harus diisi')),
      );
      return;
    }

    final entry = JournalEntry(
      id: widget.initial?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      description: _desc.text.trim(),
      date: DateFormat('yyyy-MM-dd').format(_selectedDate),
      time: _selectedTime.format(context),
      imageData: _imageData,
    );

    widget.onSave(entry);

    // ✅ Tambahan: Simpan gambar otomatis ke Galeri
    if (_imageData != null) {
      final prefs = await SharedPreferences.getInstance();
      final storedImages = prefs.getStringList('gallery_images') ?? [];

      // Ambil hanya isi base64 tanpa prefix
      final cleanedData = _imageData!.split(',').last;

      if (!storedImages.contains(cleanedData)) {
        storedImages.add(cleanedData);
        await prefs.setStringList('gallery_images', storedImages);
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Catatan disimpan')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? 'Tambah Catatan' : 'Edit Catatan'),
        actions: [
          IconButton(onPressed: _save, icon: const Icon(Icons.save)),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ListView(
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Judul'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _desc,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(DateFormat('yyyy-MM-dd').format(_selectedDate)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time),
                    label: Text(_selectedTime.format(context)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    if (_imageData != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(_imageData!, height: 180, fit: BoxFit.cover),
                      )
                    else
                      Container(
                        height: 180,
                        color: Colors.grey[200],
                        child: const Center(child: Icon(Icons.photo, size: 48)),
                      ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: _pickImageWeb,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Pilih Foto'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _save,
        child: const Icon(Icons.check),
      ),
    );
  }
}
