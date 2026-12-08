import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/prefs_store.dart';

/// 4 til qo'llab-quvvatlashi: uz / en / ru / tr (`block-01.js` bilan 1:1).
class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  static const supported = {'uz': 'O’zbekcha', 'en': 'English', 'ru': 'Русский', 'tr': 'Türkçe'};

  String t(String uz, {String? en, String? ru, String? tr}) => switch (lang) {
        'en' => en ?? uz,
        'ru' => ru ?? uz,
        'tr' => tr ?? uz,
        _ => uz,
      };

  String get home => t('Bosh sahifa', en: 'Home', ru: 'Главная', tr: 'Ana sayfa');
  String get tasks => t('Vazifalar', en: 'Tasks', ru: 'Задачи', tr: 'Görevler');
  String get focus => t('Fokus', en: 'Focus', ru: 'Фокус', tr: 'Odak');
  String get stats => t('Statistika', en: 'Stats', ru: 'Статистика', tr: 'İstatistik');
  String get f40 => t('40 kun', en: '40 days', ru: '40 дней', tr: '40 gün');
  String get apps => t('Ilovalar', en: 'Apps', ru: 'Приложения', tr: 'Uygulamalar');
  String get settings => t('Sozlamalar', en: 'Settings', ru: 'Настройки', tr: 'Ayarlar');
  String get language => t('Til', en: 'Language', ru: 'Язык', tr: 'Dil');
  String get pinLock => t('PIN qulf', en: 'PIN Lock', ru: 'PIN-код', tr: 'PIN Kilidi');
  String get tables => t('Jadvallar', en: 'Tables', ru: 'Таблицы', tr: 'Tablolar');
}

class LangNotifier extends StateNotifier<String> {
  final PrefsStore _prefs;
  LangNotifier(this._prefs) : super(_prefs.getString('tracker-lang') ?? 'uz');

  Future<void> setLang(String lang) async {
    state = lang;
    await _prefs.setString('tracker-lang', lang);
  }
}

final langProvider = StateNotifierProvider<LangNotifier, String>((ref) {
  return LangNotifier(ref.watch(prefsStoreProvider));
});

final stringsProvider = Provider<AppStrings>((ref) {
  return AppStrings(ref.watch(langProvider));
});
