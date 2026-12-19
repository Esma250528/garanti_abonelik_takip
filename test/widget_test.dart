import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:garanti_abonelik_takip/models/item.dart';

import 'package:garanti_abonelik_takip/main.dart';
import 'package:garanti_abonelik_takip/services/notification_service.dart';
import 'package:garanti_abonelik_takip/utils/date_helpers.dart';
import 'package:garanti_abonelik_takip/utils/notification_plan.dart';
import 'package:garanti_abonelik_takip/utils/urgency.dart';
import 'package:garanti_abonelik_takip/widgets/summary_card.dart';

/// Bildirim çağrılarını yalnızca kaydeden sahte servis.
class FakeNotifier implements ItemNotifier {
  final calls = <String>[];

  @override
  Future<void> init() async => calls.add('init');

  @override
  Future<void> scheduleFor(Item item) async =>
      calls.add('schedule:${item.id}:${item.title}');

  @override
  Future<void> cancelFor(String itemId) async => calls.add('cancel:$itemId');

  @override
  Future<void> rescheduleAll(List<Item> items) async =>
      calls.add('rescheduleAll:${items.length}');
}

/// Uygulamayı gerçekçi bir telefon ekranında (412x915) açar.
/// Varsayılan 800x600 test yüzeyi, kartların hepsini göstermeye yetmez.
Future<void> pumpApp(WidgetTester tester, {ItemNotifier? notifier}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GarantiAbonelikApp(notifier: notifier ?? FakeNotifier()),
  );
}

/// Platform kanalına giden titreşim isteklerini kaydeder.
/// (Testler Android hedefiyle çalışır, yani titreşim kodu gerçekten çağrılır.)
List<String> recordHaptics(WidgetTester tester) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add(call.arguments as String? ?? 'vibrate');
      }
      return null;
    },
  );
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, null));
  return calls;
}

void main() {
  group('bildirim planı', () {
    final now = DateTime(2027, 1, 1, 12);
    Item make(ItemType type, DateTime end) =>
        Item(id: 'x1', title: 'Netflix', type: type, endDate: end);

    test('7 gün kala ve bitiş gününde saat 09:00 için iki bildirim', () {
      final plans =
          planNotifications(make(ItemType.abonelik, DateTime(2027, 2, 20)),
              now: now);
      expect(plans, hasLength(2));
      expect(plans[0].kind, NotificationKind.approaching);
      expect(plans[0].when, DateTime(2027, 2, 13, 9));
      expect(plans[0].title, 'Süresi yaklaşıyor: Netflix');
      expect(plans[0].body, contains('7 gün sonra (20.02.2027)'));
      expect(plans[1].kind, NotificationKind.expired);
      expect(plans[1].when, DateTime(2027, 2, 20, 9));
      expect(plans[1].title, 'Süresi doldu: Netflix');
      expect(plans[1].body, contains('aboneliğinin süresi bugün'));
    });

    test('garanti metni ayrı', () {
      final plans = planNotifications(
          make(ItemType.garanti, DateTime(2027, 2, 20)),
          now: now);
      expect(plans[0].body, startsWith('Netflix garantisi 7 gün sonra'));
      expect(plans[1].body, contains('garantisinin süresi bugün'));
    });

    test('zamanı geçmiş bildirimler planlanmaz', () {
      // 3 gün kala eklenen kayıt: "yaklaşıyor" zamanı geçmiş, yalnızca "doldu".
      final soon = planNotifications(
          make(ItemType.garanti, DateTime(2027, 1, 4)),
          now: now);
      expect(soon.map((p) => p.kind), [NotificationKind.expired]);

      // Süresi zaten dolmuş kayıt: hiç bildirim yok.
      final past = planNotifications(
          make(ItemType.garanti, DateTime(2026, 12, 1)),
          now: now);
      expect(past, isEmpty);
    });

    test('kimlikler sabit, farklı ve Android int aralığında', () {
      final a = notificationIdFor('1700000000000000', NotificationKind.approaching);
      final b = notificationIdFor('1700000000000000', NotificationKind.expired);
      final c = notificationIdFor('1700000000000001', NotificationKind.approaching);
      expect(a,
          notificationIdFor('1700000000000000', NotificationKind.approaching));
      expect({a, b, c}, hasLength(3));
      for (final id in [a, b, c]) {
        expect(id, inInclusiveRange(0, 0x7fffffff));
      }
    });
  });

  group('gerçek bildirim servisi güvenli çalışır', () {
    final item = Item(
      id: 'z',
      title: 'Test',
      type: ItemType.garanti,
      endDate: DateTime.now().add(const Duration(days: 30)),
    );

    Future<void> exercise() async {
      final service = LocalNotificationService();
      await service.init();
      await service.rescheduleAll([item]);
      await service.scheduleFor(item);
      await service.cancelFor(item.id);
    }

    test('eklenti kayıtlı değilken (Android hedefi) hata fırlatmaz', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await expectLater(exercise(), completes);
    });

    test('desteklenmeyen platformda (Windows) hiçbir şey yapmaz', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(LocalNotificationService.isSupportedPlatform, isFalse);
      await expectLater(exercise(), completes);
    });
  });

  testWidgets('Ekleme/düzenleme/silme bildirimleri günceller', (tester) async {
    final item = Item(
      id: '42',
      title: 'Buzdolabı',
      type: ItemType.garanti,
      endDate: DateTime.now().add(const Duration(days: 100)),
    );
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode([item.toJson()]),
    });
    final notifier = FakeNotifier();

    await pumpApp(tester, notifier: notifier);
    await tester.pumpAndSettle();
    // Açılışta bekleyen bildirimler kayıtlarla eşitlenir.
    expect(notifier.calls, ['rescheduleAll:1']);

    // Düzenleme → aynı id ile yeniden zamanlama.
    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Buzdolabı'), 'Fırın');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(notifier.calls.last, 'schedule:42:Fırın');

    // Silme → bildirimler iptal.
    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();
    expect(notifier.calls.last, 'cancel:42');
  });

  testWidgets('Silme, kritik kayda dokunma ve filtre titreşim tetikler',
      (tester) async {
    final now = DateTime.now();
    final items = [
      Item(
        id: 'k',
        title: 'Kritik kayıt',
        type: ItemType.abonelik,
        endDate: DateTime(now.year, now.month, now.day + 2),
      ),
      Item(
        id: 'n',
        title: 'Normal kayıt',
        type: ItemType.garanti,
        endDate: DateTime(now.year, now.month, now.day + 200),
      ),
    ];
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode(items.map((e) => e.toJson()).toList()),
    });
    final haptics = recordHaptics(tester);

    await pumpApp(tester);
    await tester.pumpAndSettle();

    // Filtre çipi → hafif seçim tıkı.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Garanti'));
    await tester.pumpAndSettle();
    expect(haptics.last, 'HapticFeedbackType.selectionClick');

    // Kritik kayda dokunma → orta şiddette uyarı.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tümü'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kritik kayıt'));
    await tester.pumpAndSettle();
    expect(haptics.last, 'HapticFeedbackType.mediumImpact');
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Silme → orta şiddette darbe.
    haptics.clear();
    await tester.tap(find.byTooltip('Sil').first);
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
  });

  group('calculateRemainingDays', () {
    final today = DateTime(2026, 11, 29, 15, 30);

    test('gelecekteki tarih için pozitif gün döner', () {
      expect(calculateRemainingDays(DateTime(2026, 12, 9), today: today), 10);
    });

    test('bugün için 0 döner (saat farkı önemsiz)', () {
      expect(calculateRemainingDays(DateTime(2026, 11, 29), today: today), 0);
    });

    test('geçmiş tarih için negatif gün döner', () {
      expect(calculateRemainingDays(DateTime(2026, 11, 26), today: today), -3);
    });
  });

  testWidgets('Ana ekran boş liste mesajını gösterir', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Henüz kayıt yok'), findsOneWidget);
  });

  testWidgets('Sil butonu kaydı ekrandan ve kalıcı kayıttan kaldırır',
      (tester) async {
    final item = Item(
      id: '1',
      title: 'Buzdolabı',
      type: ItemType.garanti,
      endDate: DateTime(2030, 1, 1),
    );
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode([item.toJson()]),
    });

    await pumpApp(tester);
    await tester.pumpAndSettle();
    expect(find.text('Buzdolabı'), findsOneWidget);

    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();

    expect(find.text('Buzdolabı'), findsNothing);
    expect(find.textContaining('Henüz kayıt yok'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('items')!), isEmpty);
  });

  testWidgets('Düzenle formu dolu açılır, kayıt güncellenir ve kalıcı yazılır',
      (tester) async {
    final item = Item(
      id: '42',
      title: 'Buzdolabı',
      type: ItemType.garanti,
      endDate: DateTime(2030, 1, 1),
      priceOrNote: 'Fatura çekmecede',
    );
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode([item.toJson()]),
    });

    await pumpApp(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();

    // Form mevcut verilerle önceden dolu olmalı.
    expect(find.text('Kaydı Düzenle'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Buzdolabı'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, 'Fatura çekmecede'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Buzdolabı'),
      'Çamaşır Makinesi',
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Çamaşır Makinesi'), findsOneWidget);
    expect(find.text('Buzdolabı'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('items')!) as List<dynamic>;
    expect(saved, hasLength(1));
    expect(saved.first['id'], '42');
    expect(saved.first['title'], 'Çamaşır Makinesi');
  });

  testWidgets('Filtre ve sıralama listeyi anında günceller', (tester) async {
    final now = DateTime.now();
    final items = [
      Item(
        id: 'g',
        title: 'Buzdolabı',
        type: ItemType.garanti,
        endDate: now.add(const Duration(days: 300)),
      ),
      Item(
        id: 'a',
        title: 'Netflix',
        type: ItemType.abonelik,
        endDate: now.add(const Duration(days: 10)),
      ),
    ];
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode(items.map((e) => e.toJson()).toList()),
    });

    await pumpApp(tester);
    await tester.pumpAndSettle();

    double y(String text) => tester.getTopLeft(find.text(text)).dy;

    // Varsayılan: Tümü + Azdan Çoğa → Netflix üstte.
    expect(y('Netflix') < y('Buzdolabı'), isTrue);

    // Çoktan Aza → Buzdolabı üstte.
    await tester.tap(find.text('Kalan Gün: Azdan Çoğa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kalan Gün: Çoktan Aza').last);
    await tester.pumpAndSettle();
    expect(y('Buzdolabı') < y('Netflix'), isTrue);

    // Garanti filtresi → yalnızca Buzdolabı.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Garanti'));
    await tester.pumpAndSettle();
    expect(find.text('Buzdolabı'), findsOneWidget);
    expect(find.text('Netflix'), findsNothing);

    // Filtre açıkken silme: liste ve filtre bozulmadan güncellenir.
    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Bu filtreye uyan kayıt yok.'), findsOneWidget);

    // Tümü → kalan abonelik geri görünür.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tümü'));
    await tester.pumpAndSettle();
    expect(find.text('Netflix'), findsOneWidget);
  });

  group('urgency seviyeleri', () {
    test('sınır değerler doğru seviyeye düşer', () {
      expect(urgencyFor(-3), UrgencyLevel.expired);
      expect(urgencyFor(0), UrgencyLevel.expired);
      expect(urgencyFor(1), UrgencyLevel.critical);
      expect(urgencyFor(7), UrgencyLevel.critical);
      expect(urgencyFor(8), UrgencyLevel.approaching);
      expect(urgencyFor(30), UrgencyLevel.approaching);
      expect(urgencyFor(31), UrgencyLevel.normal);
    });

    test('rozet metinleri', () {
      expect(urgencyLabel(0), 'Süresi Doldu');
      expect(urgencyLabel(-5), 'Süresi Doldu');
      expect(urgencyLabel(3), 'Kritik: 3 gün');
      expect(urgencyLabel(15), 'Yaklaşıyor: 15 gün');
      expect(urgencyLabel(90), '90 gün');
    });
  });

  testWidgets('Kartlarda kalan güne göre rozet görünür', (tester) async {
    final now = DateTime.now();
    Item make(String id, int days) => Item(
          id: id,
          title: 'Kayıt $id',
          type: ItemType.garanti,
          endDate: DateTime(now.year, now.month, now.day + days),
        );
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode(
        [make('a', -2), make('b', 3), make('c', 15), make('d', 90)]
            .map((e) => e.toJson())
            .toList(),
      ),
    });

    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Süresi Doldu'), findsOneWidget);
    expect(find.text('Kritik: 3 gün'), findsOneWidget);
    expect(find.text('Yaklaşıyor: 15 gün'), findsOneWidget);
    expect(find.text('90 gün'), findsOneWidget);
  });

  testWidgets('Özet kartı sayıları gösterir, odaklar ve anında güncellenir',
      (tester) async {
    final now = DateTime.now();
    Item make(String id, int days) => Item(
          id: id,
          title: 'Kayıt $id',
          type: ItemType.garanti,
          endDate: DateTime(now.year, now.month, now.day + days),
        );
    SharedPreferences.setMockInitialValues({
      'items': jsonEncode(
        [make('a', -2), make('b', 3), make('c', 15), make('d', 90)]
            .map((e) => e.toJson())
            .toList(),
      ),
    });

    await pumpApp(tester);
    await tester.pumpAndSettle();

    Finder inSummary(String text) => find.descendant(
          of: find.byType(SummaryCard),
          matching: find.text(text),
        );

    // Toplam 4, Yaklaşan 2 (3 ve 15 gün), Süresi Dolan 1.
    expect(inSummary('4'), findsOneWidget);
    expect(inSummary('2'), findsOneWidget);
    expect(inSummary('1'), findsOneWidget);

    // "Süresi Dolan" kutusu → yalnızca süresi dolmuş kayıt listelenir.
    await tester.tap(find.text('Süresi Dolan'));
    await tester.pumpAndSettle();
    expect(find.text('Kayıt a'), findsOneWidget);
    expect(find.text('Kayıt b'), findsNothing);

    // "Yaklaşan Bitiş" kutusu → 1-30 gün kalanlar.
    await tester.tap(find.text('Yaklaşan Bitiş'));
    await tester.pumpAndSettle();
    expect(find.text('Kayıt b'), findsOneWidget);
    expect(find.text('Kayıt c'), findsOneWidget);
    expect(find.text('Kayıt a'), findsNothing);
    expect(find.text('Kayıt d'), findsNothing);

    // Odak açıkken silme: sayılar anında güncellenir.
    await tester.tap(find.byTooltip('Sil').first);
    await tester.pumpAndSettle();
    expect(inSummary('3'), findsOneWidget); // Toplam
    expect(inSummary('1'), findsNWidgets(2)); // Yaklaşan ve Süresi Dolan

    // "Toplam Kayıt" → tüm filtreler sıfırlanır.
    await tester.tap(find.text('Toplam Kayıt'));
    await tester.pumpAndSettle();
    expect(find.text('Kayıt a'), findsOneWidget);
    expect(find.text('Kayıt d'), findsOneWidget);
  });

  test('Item JSON dönüşümü veriyi korur', () {
    final item = Item(
      id: '1',
      title: 'Netflix',
      type: ItemType.abonelik,
      endDate: DateTime(2026, 12, 31),
      priceOrNote: '149,99 TL',
    );
    final copy = Item.fromJson(item.toJson());
    expect(copy.title, 'Netflix');
    expect(copy.type, ItemType.abonelik);
    expect(copy.endDate, DateTime(2026, 12, 31));
    expect(copy.priceOrNote, '149,99 TL');
  });
}
