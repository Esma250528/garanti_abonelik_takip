/// Kaydın türü: bir ürün garantisi mi, yoksa bir abonelik mi?
enum ItemType {
  garanti('Garanti'),
  abonelik('Abonelik');

  const ItemType(this.label);

  /// Ekranda gösterilecek okunaklı isim.
  final String label;
}

/// Takip edilen tek bir garanti veya abonelik kaydı.
class Item {
  const Item({
    required this.id,
    required this.title,
    required this.type,
    required this.endDate,
    this.priceOrNote = '',
  });

  /// Her kayda özel benzersiz kimlik.
  final String id;

  /// Kaydın adı (ör. "Buzdolabı", "Netflix").
  final String title;

  /// Garanti mi abonelik mi?
  final ItemType type;

  /// Garantinin bittiği veya aboneliğin yenileneceği tarih.
  final DateTime endDate;

  /// Abonelik için fiyat, garanti için kısa bir not. Boş olabilir.
  final String priceOrNote;

  /// Kaydı, yerel depolamaya yazılabilecek bir Map'e çevirir.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type.name,
        'endDate': endDate.toIso8601String(),
        'priceOrNote': priceOrNote,
      };

  /// [toJson] ile kaydedilmiş Map'ten kaydı geri oluşturur.
  factory Item.fromJson(Map<String, dynamic> json) => Item(
        id: json['id'] as String,
        title: json['title'] as String,
        type: ItemType.values.byName(json['type'] as String),
        endDate: DateTime.parse(json['endDate'] as String),
        priceOrNote: json['priceOrNote'] as String? ?? '',
      );
}
