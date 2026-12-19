import 'package:flutter/material.dart';

import '../models/item.dart';
import '../utils/date_helpers.dart';
import '../utils/haptics.dart';

/// Garanti/abonelik kaydı ekleme ve düzenleme ekranı.
///
/// [initialItem] verilirse form o kaydın bilgileriyle dolu açılır
/// (düzenleme modu) ve kaydedilen kayıt aynı id'yi korur.
/// Kaydet'e basılınca oluşturulan [Item], Navigator.pop ile
/// bir önceki ekrana (HomeScreen) geri gönderilir.
class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key, this.initialItem});

  /// Düzenlenecek kayıt; yeni kayıt eklenirken null.
  final Item? initialItem;

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _priceOrNoteController = TextEditingController();

  ItemType _selectedType = ItemType.garanti;
  DateTime? _selectedEndDate;

  bool get _isEditing => widget.initialItem != null;

  @override
  void initState() {
    super.initState();
    // Düzenleme modunda formu mevcut verilerle doldur.
    final item = widget.initialItem;
    if (item != null) {
      _titleController.text = item.title;
      _priceOrNoteController.text = item.priceOrNote;
      _selectedType = item.type;
      _selectedEndDate = item.endDate;
    }
  }

  @override
  void dispose() {
    // Controller'lar bellekte yer tutar; ekran kapanınca temizlenmeli.
    _titleController.dispose();
    _priceOrNoteController.dispose();
    super.dispose();
  }

  Future<void> _pickEndDate() async {
    final today = DateTime.now();
    final initial = _selectedEndDate ?? today;
    var firstDate = DateTime(today.year - 5);
    var lastDate = DateTime(today.year + 20);
    // Düzenlenen kaydın tarihi aralık dışındaysa takvim hata vermesin.
    if (initial.isBefore(firstDate)) firstDate = initial;
    if (initial.isAfter(lastDate)) lastDate = initial;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Bitiş tarihini seçin',
      cancelText: 'İptal',
      confirmText: 'Seç',
    );

    // Kullanıcı iptal ettiyse picked null olur.
    if (picked != null) {
      setState(() => _selectedEndDate = picked);
    }
  }

  void _save() {
    final isFormValid = _formKey.currentState!.validate();

    if (_selectedEndDate == null || !isFormValid) {
      // Eksik alan varsa kullanıcıyı hafif titreşimle uyar.
      Haptics.warning();
    }
    if (_selectedEndDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir bitiş tarihi seçin.')),
      );
      return;
    }
    if (!isFormValid) return;

    final newItem = Item(
      // Düzenlemede id korunur ki listede doğru kayıt güncellensin.
      id: widget.initialItem?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      type: _selectedType,
      endDate: _selectedEndDate!,
      priceOrNote: _priceOrNoteController.text.trim(),
    );

    Navigator.of(context).pop(newItem);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Kaydı Düzenle' : 'Yeni Kayıt'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Başlık',
                hintText: 'ör. Buzdolabı, Netflix',
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Başlık boş bırakılamaz.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            _buildTypeSelector(),
            const SizedBox(height: 16),
            _buildDateField(),
            const SizedBox(height: 16),
            TextFormField(
              controller: _priceOrNoteController,
              decoration: InputDecoration(
                labelText: _selectedType == ItemType.abonelik
                    ? 'Fiyat (isteğe bağlı)'
                    : 'Not (isteğe bağlı)',
                hintText: _selectedType == ItemType.abonelik
                    ? 'ör. 149,99 TL / ay'
                    : 'ör. Fatura çekmecede',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSelector() {
    return SegmentedButton<ItemType>(
      segments: const [
        ButtonSegment(
          value: ItemType.garanti,
          label: Text('Garanti'),
          icon: Icon(Icons.verified_user),
        ),
        ButtonSegment(
          value: ItemType.abonelik,
          label: Text('Abonelik'),
          icon: Icon(Icons.autorenew),
        ),
      ],
      selected: {_selectedType},
      onSelectionChanged: (selection) {
        setState(() => _selectedType = selection.first);
      },
    );
  }

  Widget _buildDateField() {
    final date = _selectedEndDate;

    return OutlinedButton.icon(
      onPressed: _pickEndDate,
      icon: const Icon(Icons.calendar_today),
      label: Text(
        date == null
            ? 'Bitiş tarihi seç'
            : 'Bitiş: ${formatDate(date)} '
                '(${calculateRemainingDays(date)} gün)',
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }
}
