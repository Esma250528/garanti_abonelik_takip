import 'package:flutter/material.dart';

import '../models/item.dart';
import '../utils/date_helpers.dart';
import '../utils/urgency.dart';

/// Listede tek bir kaydı gösteren kart.
///
/// Solda aciliyet rengindeki şerit, renkli tür ikonu ve rozet;
/// acil seviyelerde ayrıca renkli kenarlık. Renk/ikon eşleşmesi
/// [UrgencyStyle] içinde tek yerde tanımlıdır.
class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final Item item;

  /// Düzenle butonuna veya karta dokunulunca çağrılır.
  final VoidCallback onEdit;

  /// Çöp kutusu butonuna basılınca çağrılır.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final remainingDays = calculateRemainingDays(item.endDate);
    final level = urgencyFor(remainingDays);
    final style = UrgencyStyle.of(level);
    final isWarranty = item.type == ItemType.garanti;
    final isUrgent = level != UrgencyLevel.normal;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isUrgent
              ? style.color.withValues(alpha: 0.6)
              : scheme.outlineVariant,
          width: isUrgent ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onEdit,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Aciliyet şeridi: kartı hızlıca taramayı kolaylaştırır.
              Container(width: 5, color: style.color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: style.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isWarranty
                              ? Icons.verified_user_outlined
                              : Icons.autorenew,
                          color: style.color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _buildDetails(theme)),
                      _buildActions(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetails(ThemeData theme) {
    final remainingDays = calculateRemainingDays(item.endDate);
    final style = UrgencyStyle.of(urgencyFor(remainingDays));
    final isWarranty = item.type == ItemType.garanti;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 2,
          children: [
            _MetaInfo(
              icon: Icons.category_outlined,
              text: item.type.label,
            ),
            _MetaInfo(
              icon: Icons.event_outlined,
              text: formatDate(item.endDate),
            ),
            if (item.priceOrNote.isNotEmpty)
              _MetaInfo(
                icon: isWarranty
                    ? Icons.sticky_note_2_outlined
                    : Icons.payments_outlined,
                text: item.priceOrNote,
              ),
          ],
        ),
        const SizedBox(height: 10),
        UrgencyBadge(label: urgencyLabel(remainingDays), style: style),
      ],
    );
  }

  Widget _buildActions() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
          tooltip: 'Düzenle',
          visualDensity: VisualDensity.compact,
        ),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline),
          color: Colors.red.shade700,
          tooltip: 'Sil',
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

/// Küçük ikon + metin bilgi satırı (tür, tarih, not/fiyat).
class _MetaInfo extends StatelessWidget {
  const _MetaInfo({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: color),
          ),
        ),
      ],
    );
  }
}

/// Her aciliyet seviyesinin rengi ve ikonu.
class UrgencyStyle {
  const UrgencyStyle(this.color, this.icon);

  final Color color;
  final IconData icon;

  static UrgencyStyle of(UrgencyLevel level) {
    switch (level) {
      case UrgencyLevel.expired:
        return UrgencyStyle(Colors.red.shade700, Icons.error_outline);
      case UrgencyLevel.critical:
        return UrgencyStyle(
            Colors.deepOrange.shade700, Icons.warning_amber_rounded);
      case UrgencyLevel.approaching:
        // Saf sarı açık zeminde okunmaz; koyu kehribar kullanılır.
        return UrgencyStyle(Colors.amber.shade800, Icons.schedule);
      case UrgencyLevel.normal:
        return UrgencyStyle(Colors.teal.shade600, Icons.check_circle_outline);
    }
  }
}

/// Kalan gün durumunu ikon + metinle gösteren renkli rozet.
class UrgencyBadge extends StatelessWidget {
  const UrgencyBadge({super.key, required this.label, required this.style});

  final String label;
  final UrgencyStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 15, color: style.color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: style.color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
