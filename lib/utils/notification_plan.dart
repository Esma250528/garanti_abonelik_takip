import '../models/item.dart';
import 'date_helpers.dart';

/// Bitişten kaç gün önce "yaklaşıyor" bildirimi gönderilir.
/// "Kritik" rozetinin başladığı gün (7) ile aynıdır.
const int reminderDaysBefore = 7;

/// Bildirimlerin gönderileceği saat (yerel saat). Gece rahatsız etmesin.
const int notificationHour = 9;

/// Bildirim türü.
enum NotificationKind {
  /// Bitişe [reminderDaysBefore] gün kala.
  approaching,

  /// Bitiş gününde.
  expired,
}

/// Bir kayıt için zamanlanacak tek bir bildirim.
///
/// Eklentiden bağımsızdır; böylece hangi bildirimin ne zaman ve hangi
/// metinle gideceği cihaz olmadan test edilebilir.
class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.kind,
    required this.when,
    required this.title,
    required this.body,
  });

  final int id;
  final NotificationKind kind;

  /// Yerel saatle gönderim zamanı.
  final DateTime when;

  final String title;
  final String body;
}

/// Kaydın bildirim kimliği. Aynı kayıt her zaman aynı kimliği alır,
/// böylece düzenleme/silmede eski bildirim bulunup iptal edilebilir.
///
/// String.hashCode çalıştırmalar arasında aynı kalmak zorunda olmadığı için
/// sabit bir özet (FNV-1a) kullanılır. Sonuç Android'in kabul ettiği
/// 32 bit pozitif tamsayı aralığındadır.
int notificationIdFor(String itemId, NotificationKind kind) {
  var hash = 0x811c9dc5;
  for (final unit in itemId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return (hash & 0x3fffffff) * 2 + kind.index;
}

/// Kaydın iki olası bildirim kimliği (iptal için).
List<int> allNotificationIdsFor(String itemId) => [
      for (final kind in NotificationKind.values)
        notificationIdFor(itemId, kind),
    ];

/// Kayıt için gelecekte kalan bildirimleri hesaplar.
/// Zamanı geçmiş bildirimler listeye alınmaz.
List<PlannedNotification> planNotifications(Item item, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final end = item.endDate;
  final isWarranty = item.type == ItemType.garanti;
  final date = formatDate(end);

  final approachingAt = DateTime(
      end.year, end.month, end.day - reminderDaysBefore, notificationHour);
  final expiredAt = DateTime(end.year, end.month, end.day, notificationHour);

  final plans = <PlannedNotification>[
    PlannedNotification(
      id: notificationIdFor(item.id, NotificationKind.approaching),
      kind: NotificationKind.approaching,
      when: approachingAt,
      title: 'Süresi yaklaşıyor: ${item.title}',
      body: isWarranty
          ? '${item.title} garantisi $reminderDaysBefore gün sonra ($date) '
              'bitiyor. Gerekirse servise şimdiden başvurun.'
          : '${item.title} aboneliği $reminderDaysBefore gün sonra ($date) '
              'bitiyor veya yenileniyor. İptal ya da yenileme için kontrol edin.',
    ),
    PlannedNotification(
      id: notificationIdFor(item.id, NotificationKind.expired),
      kind: NotificationKind.expired,
      when: expiredAt,
      title: 'Süresi doldu: ${item.title}',
      body: isWarranty
          ? '${item.title} garantisinin süresi bugün ($date) doldu.'
          : '${item.title} aboneliğinin süresi bugün ($date) doldu. '
              'Yenilendiyse uygulamada yeni tarihi girin.',
    ),
  ];

  return plans.where((p) => p.when.isAfter(current)).toList();
}
