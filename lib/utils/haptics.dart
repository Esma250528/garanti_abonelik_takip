import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Uygulama genelinde tek yerden yönetilen hafif dokunsal geri bildirim.
///
/// Flutter'ın yerleşik [HapticFeedback] API'sini kullanır; ek paket gerekmez.
/// Titreşim yalnızca Android ve iOS'ta denenir. Web, Windows, macOS ve
/// Linux'ta hiçbir şey yapmaz. Cihazda titreşim motoru yoksa veya kullanıcı
/// sistemden kapattıysa işletim sistemi isteği sessizce yok sayar;
/// beklenmeyen bir platform hatası da yakalanır, uygulama asla çökmez.
class Haptics {
  Haptics._();

  static bool get _isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Filtre, sıralama ve özet kutusu gibi seçimlerde çok hafif "tık".
  static void selection() => _run(HapticFeedback.selectionClick);

  /// Kayıt eklendi/güncellendi gibi başarılı işlemlerde hafif darbe.
  static void success() => _run(HapticFeedback.lightImpact);

  /// Kritik/süresi dolmuş kayda dokunma veya form hatası gibi
  /// dikkat isteyen durumlarda orta şiddette darbe.
  static void warning() => _run(HapticFeedback.mediumImpact);

  /// Kayıt silindiğinde orta şiddette darbe.
  static void delete() => _run(HapticFeedback.mediumImpact);

  static void _run(Future<void> Function() feedback) {
    if (!_isSupported) return;
    // Sonucu beklenmez: arayüz titreşim yüzünden asla gecikmesin.
    feedback().catchError((Object _) {});
  }
}
