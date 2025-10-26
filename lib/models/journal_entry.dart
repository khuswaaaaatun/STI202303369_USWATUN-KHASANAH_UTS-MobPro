/// Model class untuk menyimpan data catatan jurnal
class JournalEntry {
  /// ID unik untuk setiap catatan
  final String id;
   /// Judul catatan
  final String title;
  /// Isi atau deskripsi catatan
  final String description;
  /// Tanggal pembuatan catatan (format: dd-MM-yyyy)
  final String date;
  /// Waktu catatan dibuat (format: HH:mm)
  final String time;
  /// Gambar disimpan dalam bentuk Base64 (opsional)
  final String? imageData;

  JournalEntry({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.time,
    this.imageData,
  });

  /// Konversi object ke JSON (untuk penyimpanan File I/O)
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'date': date,
        'time': time,
        'imageData': imageData,
      };

  /// Membuat object kembali dari JSON
  factory JournalEntry.fromJson(Map<String, dynamic> json) => JournalEntry(
        id: json['id'],
        title: json['title'],
        description: json['description'],
        date: json['date'],
        time: json['time'],
        imageData: json['imageData'],
      );
}
