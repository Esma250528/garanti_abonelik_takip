import 'package:flutter/material.dart';

/// Özet kutusuna dokununca listenin odaklandığı durum.
enum StatusFocus {
  /// Durum filtresi yok.
  all,

  /// Yalnızca 1-30 gün kalan kayıtlar.
  upcoming,

  /// Yalnızca süresi dolmuş kayıtlar.
  expired,
}

/// Ana ekranın üstündeki üç sayılı özet alanı.
///
/// Sayıları kendisi hesaplamaz; HomeScreen güncel listeden hesaplayıp verir.
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.total,
    required this.upcoming,
    required this.expired,
    required this.focus,
    required this.onFocusChanged,
  });

  final int total;
  final int upcoming;
  final int expired;

  /// Şu an seçili odak; ilgili kutu vurgulanır.
  final StatusFocus focus;

  /// Bir kutuya dokunulunca seçilen odakla çağrılır.
  final ValueChanged<StatusFocus> onFocusChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        _SummaryTile(
          label: 'Toplam Kayıt',
          count: total,
          color: scheme.primary,
          icon: Icons.inventory_2_outlined,
          // "Toplam" seçimi tüm filtreleri sıfırlama anlamına gelir.
          selected: false,
          onTap: () => onFocusChanged(StatusFocus.all),
        ),
        const SizedBox(width: 10),
        _SummaryTile(
          label: 'Yaklaşan Bitiş',
          count: upcoming,
          color: Colors.amber.shade800,
          icon: Icons.schedule,
          selected: focus == StatusFocus.upcoming,
          onTap: () => onFocusChanged(StatusFocus.upcoming),
        ),
        const SizedBox(width: 10),
        _SummaryTile(
          label: 'Süresi Dolan',
          count: expired,
          color: Colors.red.shade700,
          icon: Icons.error_outline,
          selected: focus == StatusFocus.expired,
          onTap: () => onFocusChanged(StatusFocus.expired),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Expanded(
      child: Material(
        color: selected ? color.withValues(alpha: 0.10) : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? color : scheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(height: 10),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 26,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
