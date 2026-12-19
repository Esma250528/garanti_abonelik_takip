/// Bugünden [endDate] tarihine kaç gün kaldığını hesaplar.
///
/// - Pozitif sayı: o kadar gün kaldı.
/// - 0: bitiş tarihi bugün.
/// - Negatif sayı: süre o kadar gün önce doldu.
///
/// Saat bilgisi yok sayılır; yalnızca takvim günleri karşılaştırılır.
/// UTC kullanılmasının sebebi, yaz saati geçişlerinde bir günün
/// 23 veya 25 saat sürmesinin hesabı bozmasını önlemektir.
int calculateRemainingDays(DateTime endDate, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final start = DateTime.utc(now.year, now.month, now.day);
  final end = DateTime.utc(endDate.year, endDate.month, endDate.day);
  return end.difference(start).inDays;
}

/// Tarihi "29.11.2026" biçiminde yazar.
String formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day.$month.${date.year}';
}
