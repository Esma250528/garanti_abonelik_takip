/// Kalan gün sayısına göre kaydın aciliyet seviyesi.
enum UrgencyLevel {
  /// Süresi dolmuş veya bugün bitiyor (0 gün ve altı).
  expired,

  /// 1-7 gün kaldı.
  critical,

  /// 8-30 gün kaldı.
  approaching,

  /// 30 günden fazla kaldı.
  normal,
}

/// Kalan gün sayısını aciliyet seviyesine çevirir.
UrgencyLevel urgencyFor(int remainingDays) {
  if (remainingDays <= 0) return UrgencyLevel.expired;
  if (remainingDays <= 7) return UrgencyLevel.critical;
  if (remainingDays <= 30) return UrgencyLevel.approaching;
  return UrgencyLevel.normal;
}

/// Özet kartındaki "Süresi Dolan" sayısına girer mi? (0 gün ve altı)
bool isExpired(int remainingDays) =>
    urgencyFor(remainingDays) == UrgencyLevel.expired;

/// Özet kartındaki "Yaklaşan Bitiş" sayısına girer mi?
/// Kritik ve Yaklaşıyor rozetlerinin toplamı: 1-30 gün.
bool isUpcoming(int remainingDays) {
  final level = urgencyFor(remainingDays);
  return level == UrgencyLevel.critical || level == UrgencyLevel.approaching;
}

/// Rozette gösterilecek metin.
String urgencyLabel(int remainingDays) {
  switch (urgencyFor(remainingDays)) {
    case UrgencyLevel.expired:
      return 'Süresi Doldu';
    case UrgencyLevel.critical:
      return 'Kritik: $remainingDays gün';
    case UrgencyLevel.approaching:
      return 'Yaklaşıyor: $remainingDays gün';
    case UrgencyLevel.normal:
      return '$remainingDays gün';
  }
}
