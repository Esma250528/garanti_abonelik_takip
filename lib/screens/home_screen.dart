import 'dart:async';

import 'package:flutter/material.dart';

import '../models/item.dart';
import '../services/item_storage.dart';
import '../services/notification_service.dart';
import '../utils/date_helpers.dart';
import '../utils/haptics.dart';
import '../utils/urgency.dart';
import '../widgets/item_card.dart';
import '../widgets/summary_card.dart';
import 'add_item_screen.dart';

/// Ana ekran: tüm kayıtları bitiş tarihine göre sıralı listeler.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.notifier});

  /// Bildirim servisi; verilmezse gerçek yerel bildirim servisi kullanılır.
  /// Testlerde sahte bir sürüm verilir.
  final ItemNotifier? notifier;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = ItemStorage();
  late final ItemNotifier _notifier =
      widget.notifier ?? LocalNotificationService();
  final List<Item> _items = [];

  /// Kayıtlar diskten okunana kadar true kalır.
  bool _isLoading = true;

  /// Seçili filtre; null ise tüm kayıtlar gösterilir.
  ItemType? _filterType;

  /// Seçili sıralama yönü.
  _SortOrder _sortOrder = _SortOrder.ascending;

  /// Özet kutusuna dokunularak seçilen durum odağı.
  StatusFocus _statusFocus = StatusFocus.all;

  bool _matchesStatus(Item item) {
    final days = calculateRemainingDays(item.endDate);
    switch (_statusFocus) {
      case StatusFocus.all:
        return true;
      case StatusFocus.upcoming:
        return isUpcoming(days);
      case StatusFocus.expired:
        return isExpired(days);
    }
  }

  /// Özet kutusuna dokunulunca çağrılır.
  /// "Toplam" tüm filtreleri sıfırlar; seçili kutuya tekrar dokunmak odağı kaldırır.
  void _onSummaryTap(StatusFocus focus) {
    Haptics.selection();
    setState(() {
      if (focus == StatusFocus.all) {
        _statusFocus = StatusFocus.all;
        _filterType = null;
      } else {
        _statusFocus = _statusFocus == focus ? StatusFocus.all : focus;
      }
    });
  }

  /// Ekranda gösterilecek liste: [_items] değiştirilmeden
  /// her build'de filtre ve sıralamaya göre yeniden hesaplanır.
  /// Böylece ekleme/silme/düzenleme sonrası seçimler kendiliğinden uygulanır.
  List<Item> get _visibleItems {
    final result = _items
        .where((e) => _filterType == null || e.type == _filterType)
        .where(_matchesStatus)
        .toList();
    // Kalan gün, bitiş tarihiyle aynı sırayı verir.
    result.sort((a, b) => _sortOrder == _SortOrder.ascending
        ? a.endDate.compareTo(b.endDate)
        : b.endDate.compareTo(a.endDate));
    return result;
  }

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  /// Uygulama açılırken önceden kaydedilmiş kayıtları yükler.
  Future<void> _loadItems() async {
    final saved = await _storage.loadItems();
    if (!mounted) return;
    setState(() {
      _items
        ..addAll(saved)
        ..sort((a, b) => a.endDate.compareTo(b.endDate));
      _isLoading = false;
    });

    // İzin ister ve bekleyen bildirimleri kayıtlarla eşitler.
    // Beklenmez: liste bildirim kurulumunu beklemeden görünür.
    unawaited(_notifier.rescheduleAll(_items));
  }

  /// Kayıt ekleme ekranını açar, dönen kaydı listeye ekler.
  Future<void> _openAddItemScreen() async {
    final newItem = await Navigator.of(context).push<Item>(
      MaterialPageRoute(builder: (_) => const AddItemScreen()),
    );

    // Kullanıcı geri tuşuyla çıktıysa newItem null olur.
    if (newItem == null) return;

    Haptics.success();
    setState(() {
      _items.add(newItem);
      // Süresi en yakın biten kayıt en üstte görünsün.
      _items.sort((a, b) => a.endDate.compareTo(b.endDate));
    });

    // Uygulama kapansa da kayıt kaybolmasın diye diske yaz.
    await _storage.saveItems(_items);
    unawaited(_notifier.scheduleFor(newItem));
  }

  /// Düzenleme ekranını kaydın mevcut verileriyle açar;
  /// dönen güncel kaydı listeye ve kalıcı kayda yazar.
  Future<void> _editItem(Item item) async {
    // Kritik veya süresi dolmuş kayda dokunulunca dikkat çekici titreşim,
    // diğerlerinde hafif seçim tıkı.
    final level = urgencyFor(calculateRemainingDays(item.endDate));
    if (level == UrgencyLevel.normal) {
      Haptics.selection();
    } else {
      Haptics.warning();
    }

    final updated = await Navigator.of(context).push<Item>(
      MaterialPageRoute(builder: (_) => AddItemScreen(initialItem: item)),
    );

    // Kullanıcı kaydetmeden çıktıysa updated null olur.
    if (updated == null) return;

    Haptics.success();
    setState(() {
      final index = _items.indexWhere((e) => e.id == updated.id);
      if (index == -1) return;
      _items[index] = updated;
      // Bitiş tarihi değişmiş olabilir; sıralamayı yenile.
      _items.sort((a, b) => a.endDate.compareTo(b.endDate));
    });

    await _storage.saveItems(_items);
    // Aynı id ile eski bildirimler iptal edilip yeni tarihe göre kurulur.
    unawaited(_notifier.scheduleFor(updated));
  }

  /// Kaydı listeden siler ve kalıcı kaydı günceller.
  Future<void> _deleteItem(Item item) async {
    Haptics.delete();
    setState(() => _items.removeWhere((e) => e.id == item.id));
    await _storage.saveItems(_items);
    unawaited(_notifier.cancelFor(item.id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Garanti & Abonelik Takip')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: _buildSummary(),
                ),
                if (_items.isEmpty)
                  const Expanded(child: _EmptyState())
                else ...[
                  _buildFilterBar(),
                  Expanded(child: _buildList()),
                ],
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddItemScreen,
        icon: const Icon(Icons.add),
        label: const Text('Ekle'),
      ),
    );
  }

  /// Sayılar her build'de tüm kayıtlardan (filtreden bağımsız) hesaplanır,
  /// bu yüzden ekleme/silme/düzenleme sonrası kendiliğinden güncellenir.
  Widget _buildSummary() {
    var upcoming = 0;
    var expired = 0;
    for (final item in _items) {
      final days = calculateRemainingDays(item.endDate);
      if (isUpcoming(days)) upcoming++;
      if (isExpired(days)) expired++;
    }

    return SummaryCard(
      total: _items.length,
      upcoming: upcoming,
      expired: expired,
      focus: _statusFocus,
      onFocusChanged: _onSummaryTap,
    );
  }

  /// Filtre çipleri (1. satır) ve sonuç sayısı + sıralama (2. satır).
  Widget _buildFilterBar() {
    final scheme = Theme.of(context).colorScheme;
    final visibleCount = _visibleItems.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('Tümü', null, Icons.apps),
                const SizedBox(width: 8),
                _buildFilterChip(
                    'Garanti', ItemType.garanti, Icons.verified_user_outlined),
                const SizedBox(width: 8),
                _buildFilterChip(
                    'Abonelik', ItemType.abonelik, Icons.autorenew),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              // Dar ekranda sıralama menüsüne yer açmak için kısalabilir.
              Expanded(
                child: Text(
                  '$visibleCount kayıt',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButtonHideUnderline(
                child: DropdownButton<_SortOrder>(
                  value: _sortOrder,
                  isDense: true,
                  icon: const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: Icon(Icons.swap_vert, size: 20),
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  items: [
                    for (final order in _SortOrder.values)
                      DropdownMenuItem(value: order, child: Text(order.label)),
                  ],
                  onChanged: (order) {
                    if (order == null || order == _sortOrder) return;
                    Haptics.selection();
                    setState(() => _sortOrder = order);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, ItemType? type, IconData icon) {
    final selected = _filterType == type;
    final scheme = Theme.of(context).colorScheme;

    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 18,
        color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
      ),
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        if (selected) return;
        Haptics.selection();
        setState(() => _filterType = type);
      },
    );
  }

  Widget _buildList() {
    final items = _visibleItems;

    if (items.isEmpty) {
      return const _MessageView(
        icon: Icons.filter_alt_off_outlined,
        text: 'Bu filtreye uyan kayıt yok.',
      );
    }

    return ListView.separated(
      // Alttaki boşluk, son kartın "Ekle" butonunun altında kalmasını önler.
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        return ItemCard(
          key: ValueKey(item.id),
          item: item,
          onEdit: () => _editItem(item),
          onDelete: () => _deleteItem(item),
        );
      },
    );
  }
}

/// Ana listedeki sıralama seçenekleri.
enum _SortOrder {
  ascending('Kalan Gün: Azdan Çoğa'),
  descending('Kalan Gün: Çoktan Aza');

  const _SortOrder(this.label);

  final String label;
}

/// Liste boşken gösterilen bilgilendirme.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const _MessageView(
      icon: Icons.inbox_outlined,
      text: 'Henüz kayıt yok.\nEklemek için aşağıdaki butona dokunun.',
    );
  }
}

/// Ortada ikon + açıklama gösteren sade bilgi alanı.
class _MessageView extends StatelessWidget {
  const _MessageView({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: color.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
