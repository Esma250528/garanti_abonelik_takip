import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/item.dart';
import '../utils/notification_plan.dart';

/// Kayıtların bitiş bildirimlerini yöneten arayüz.
///
/// HomeScreen yalnızca bu arayüzü bilir; testlerde sahte bir sürüm verilir.
abstract class ItemNotifier {
  /// Bildirimleri hazırlar, gerekiyorsa izin ister. Hata fırlatmaz.
  Future<void> init();

  /// Kaydın eski bildirimlerini iptal edip güncel olanları zamanlar.
  /// Ekleme ve düzenleme için kullanılır.
  Future<void> scheduleFor(Item item);

  /// Silinen kaydın bekleyen bildirimlerini iptal eder.
  Future<void> cancelFor(String itemId);

  /// Bekleyen tüm bildirimleri silip listeye göre yeniden kurar.
  /// Uygulama açılışında kullanılır; böylece kayıt ve bildirimler hep uyumlu kalır.
  Future<void> rescheduleAll(List<Item> items);
}

/// flutter_local_notifications ile çalışan gerçek bildirim servisi.
///
/// Güvenlik kuralları:
/// - Yalnızca Android ve iOS'ta çalışır; diğer platformlarda hiçbir şey yapmaz.
/// - Her eklenti çağrısı try/catch içindedir; hata yalnızca loglanır.
/// - İzin reddedilirse zamanlama yine yapılır ama sistem bildirimi göstermez;
///   kullanıcı izni sonradan ayarlardan açarsa bildirimler gelmeye başlar.
class LocalNotificationService implements ItemNotifier {
  LocalNotificationService();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _initFuture;

  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'expiry_reminders',
      'Bitiş hatırlatmaları',
      channelDescription:
          'Garanti ve aboneliklerin süresi yaklaşınca veya dolunca hatırlatır.',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> init() => _ensureReady();

  /// İlk çağrıda başlatır; sonraki çağrılar aynı sonucu bekler.
  /// Böylece başlatma bitmeden gelen ekleme/silme istekleri kaybolmaz.
  Future<bool> _ensureReady() => _initFuture ??= _initialize();

  Future<bool> _initialize() async {
    if (!isSupportedPlatform) return false;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // iOS izni başlatma sırasında sorar.
          iOS: DarwinInitializationSettings(),
        ),
      );
      // Android 13+ çalışma zamanı izni. Reddedilmesi hata değildir.
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      if (granted == false) {
        debugPrint('Bildirim izni reddedildi; bildirimler gösterilmeyecek.');
      }
      return true;
    } catch (e) {
      debugPrint('Bildirimler başlatılamadı: $e');
      return false;
    }
  }

  @override
  Future<void> scheduleFor(Item item) async {
    if (!await _ensureReady()) return;
    await _cancelIds(allNotificationIdsFor(item.id));
    await _schedulePlans(planNotifications(item));
  }

  @override
  Future<void> cancelFor(String itemId) async {
    if (!await _ensureReady()) return;
    await _cancelIds(allNotificationIdsFor(itemId));
  }

  @override
  Future<void> rescheduleAll(List<Item> items) async {
    if (!await _ensureReady()) return;
    try {
      // Yalnızca bekleyenleri siler; bildirim çubuğundakilere dokunmaz.
      await _plugin.cancelAllPendingNotifications();
    } catch (e) {
      debugPrint('Bekleyen bildirimler silinemedi: $e');
    }
    for (final item in List.of(items)) {
      await _schedulePlans(planNotifications(item));
    }
  }

  Future<void> _cancelIds(List<int> ids) async {
    for (final id in ids) {
      try {
        await _plugin.cancel(id: id);
      } catch (e) {
        debugPrint('Bildirim iptal edilemedi ($id): $e');
      }
    }
  }

  Future<void> _schedulePlans(List<PlannedNotification> plans) async {
    for (final plan in plans) {
      try {
        await _plugin.zonedSchedule(
          id: plan.id,
          // Yerel saat anlık zamana (UTC) çevrilir; tekrar etmeyen
          // bildirimlerde bu yeterlidir, saat dilimi veritabanı gerekmez.
          scheduledDate: tz.TZDateTime.from(plan.when, tz.UTC),
          notificationDetails: _details,
          // Tam zamanlı alarm izni istememek için esnek zamanlama:
          // sistem birkaç dakika kaydırabilir, pil tasarrufunda da çalışır.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: plan.title,
          body: plan.body,
        );
      } catch (e) {
        debugPrint('Bildirim zamanlanamadı (${plan.id}): $e');
      }
    }
  }
}
