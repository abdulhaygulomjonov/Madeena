import 'dart:convert';

/// Barcha lokal va bulut manbalari bo'yicha "foydalanuvchi ma'lumoti bormi?" tekshiruvi.
///
/// Standart 5 namoz (bajarilmagan va o'zgartirilmagan) hamda bo'sh default Zikr
/// yozuvi foydalanuvchi ma'lumoti hisoblanmaydi.
class UserDataSummary {
  final int tables;
  final int tableRows;
  final int tasks;
  final int dates;
  final int blocks;
  final int acts;
  final int daily;
  final int library;
  final int notes;
  final int timelineCustom;
  final int focusSessions;
  final int focusTasks;
  final int shopItems;
  final int memos;
  final int zikrTotal;
  final int zikrCustom;
  final bool hasProfile;

  const UserDataSummary({
    this.tables = 0,
    this.tableRows = 0,
    this.tasks = 0,
    this.dates = 0,
    this.blocks = 0,
    this.acts = 0,
    this.daily = 0,
    this.library = 0,
    this.notes = 0,
    this.timelineCustom = 0,
    this.focusSessions = 0,
    this.focusTasks = 0,
    this.shopItems = 0,
    this.memos = 0,
    this.zikrTotal = 0,
    this.zikrCustom = 0,
    this.hasProfile = false,
  });

  bool get hasAny =>
      tables > 0 ||
      tasks > 0 ||
      dates > 0 ||
      blocks > 0 ||
      acts > 0 ||
      daily > 0 ||
      library > 0 ||
      notes > 0 ||
      timelineCustom > 0 ||
      focusSessions > 0 ||
      focusTasks > 0 ||
      shopItems > 0 ||
      memos > 0 ||
      zikrTotal > 0 ||
      zikrCustom > 0 ||
      hasProfile;

  /// Foydalanuvchiga dialogda ko'rsatish uchun qisqa o'zbekcha tavsif.
  String describe() {
    final parts = <String>[];
    if (tables > 0) parts.add('$tables jadval ($tableRows qator)');
    if (tasks > 0) parts.add('$tasks vazifa');
    if (dates > 0) parts.add('$dates sana');
    if (timelineCustom > 0) parts.add('$timelineCustom jadval bandi');
    if (focusSessions > 0 || focusTasks > 0) {
      parts.add('fokus: $focusSessions seans, $focusTasks vazifa');
    }
    if (zikrTotal > 0 || zikrCustom > 0) {
      parts.add(zikrTotal > 0 ? 'zikr: $zikrTotal' : '$zikrCustom zikr turi');
    }
    if (memos > 0) parts.add('$memos eslatma');
    if (notes > 0) parts.add('$notes yozuv');
    if (blocks > 0 || acts > 0) parts.add('${blocks + acts} kunlik blok');
    if (library > 0) parts.add('$library kutubxona elementi');
    if (shopItems > 0) parts.add('$shopItems do‘kon buyumi');
    if (hasProfile) parts.add('profil');
    return parts.isEmpty ? 'Bo‘sh' : parts.join(', ');
  }
}

class SyncDataProbe {
  SyncDataProbe._();

  static const Set<String> defaultPrayerIds = {
    'p_fajr',
    'p_dhuhr',
    'p_asr',
    'p_maghrib',
    'p_isha',
  };

  /// Envelope (`{data, ls, x}`) dagi BARCHA manbalarni tekshiradi.
  static UserDataSummary summarize(Map<String, dynamic>? pack) {
    if (pack == null) return const UserDataSummary();
    final data = (pack['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final ls = (pack['ls'] as Map?)?.cast<String, dynamic>() ?? const {};
    final x = (pack['x'] as Map?)?.cast<String, dynamic>() ?? const {};
    final xPrefs = (x['prefs'] as Map?)?.cast<String, dynamic>() ?? const {};

    Object? pref(String key) => xPrefs.containsKey(key) ? xPrefs[key] : ls[key];

    final tb = (data['tb'] as Map?)?.cast<String, dynamic>() ?? const {};
    final tablesList = (tb['tables'] as List?) ?? const [];
    final tableRows = tablesList.fold<int>(
      0,
      (sum, t) => sum + ((t is Map ? (t['rows'] as List?)?.length : null) ?? 0),
    );

    final tasks = ((data['tasks'] as List?) ?? const []).length;
    final dates = ((data['dates'] as List?) ?? const []).length;
    final blocks = ((data['blocks'] as List?) ?? const []).length;
    final acts = ((data['acts'] as List?) ?? const []).length;
    final daily = ((data['daily'] as List?) ?? const []).length;
    final library = ((data['lib'] as List?) ?? const []).length;

    final sn = (data['sn'] as Map?)?.cast<String, dynamic>() ?? const {};
    final snItems = ((sn['i'] as List?) ?? const []).length;
    final snDays = ((sn['d'] as Map?) ?? const {}).length;
    final logCount = ((data['log'] as Map?) ?? const {}).length;
    final bdoneCount = ((data['bdone'] as Map?) ?? const {}).length;
    final notesCount = snItems + snDays + logCount + bdoneCount;

    // `data['zk']` — standart bo'sh yozuvni e'tiborsiz qoldiramiz.
    var zikrTotal = 0;
    var zikrCustom = 0;
    final zk = data['zk'];
    if (zk is Map) {
      final items = (zk['items'] as List?) ?? const [];
      for (final raw in items) {
        if (raw is! Map) continue;
        final c = _asInt(raw['c']);
        final r = _asInt(raw['r']);
        final tot = _asInt(raw['tot']);
        final n = (raw['n']?.toString() ?? '').trim();
        if (tot > 0) zikrTotal += tot;
        if (c > 0) zikrTotal += c;
        if (r > 0 && tot == 0) zikrTotal += r;
        final isDefaultBlank = items.length == 1 &&
            _asInt(raw['id']) == 1 &&
            (n.isEmpty || n == 'Zikr') &&
            c == 0 &&
            r == 0 &&
            tot == 0;
        if (!isDefaultBlank && n.isNotEmpty) zikrCustom++;
      }
      if ((zk['day'] as Map?)?.isNotEmpty == true) zikrCustom++;
    }

    // SharedPreferences `zk-*` kalitlari (yangi zikr ekranidan).
    final spZkTotal = _asInt(pref('zk-total'));
    final spZkCount = _asInt(pref('zk-count'));
    final spZkToday = _asInt(pref('zk-today'));
    if (spZkTotal > zikrTotal) zikrTotal = spZkTotal;
    if (spZkCount > 0 && zikrTotal == 0) zikrTotal = spZkCount;
    if (spZkToday > 0 && zikrTotal == 0) zikrTotal = spZkToday;
    final spZkList = _decodeList(pref('zk-list'));
    if (spZkList != null && spZkList.isNotEmpty) {
      for (final item in spZkList) {
        if (item is Map && !_isDefaultEmptyZikrItem(item, spZkList.length)) {
          zikrCustom++;
        }
      }
    }

    // `home-timeline`: standart 5 bajarilmagan namoz ma'lumot hisoblanmaydi.
    final timelineCustom = countCustomTimelineItems(pref('home-timeline'));

    // `nd-v1`: FocusStore seanslarni `ses`, vazifalarni `tasks` kalitida saqlaydi.
    final nd = _decodeMap(pref('nd-v1'));
    final focusSessions = ((nd?['ses'] as List?) ?? const []).length;
    final focusTasks = ((nd?['tasks'] as List?) ?? const []).length;

    // `nd-shop` (do'kon buyumlari, bonus yulduzlar, promo grants).
    final shop = _decodeMap(pref('nd-shop'));
    // `c:h1` va `i:0` har bir o'rnatishda avtomatik beriladi: foydalanuvchi ma'lumoti emas.
    final shopOwn = ((shop?['own'] as List?) ?? const [])
        .where((e) => e != 'c:h1' && e != 'i:0')
        .length;
    final shopBonus = _asInt(shop?['bonus']);
    final shopGrants = ((shop?['grants'] as Map?) ?? const {}).length;
    final shopItems = shopOwn + shopGrants + (shopBonus > 0 ? 1 : 0);

    // `nd-memos` (eslatmalar).
    final memosList = _decodeList(pref('nd-memos'));
    final memos = memosList?.length ?? 0;

    // Profil (ism, familiya yoki avatar).
    final pName = (pref('profile-name')?.toString() ?? '').trim();
    final pSurname = (pref('profile-surname')?.toString() ?? '').trim();
    final hasAvatar = x['avatar'] is Map &&
        ((x['avatar'] as Map)['b64']?.toString() ?? '').isNotEmpty;
    final hasProfile = pName.isNotEmpty || pSurname.isNotEmpty || hasAvatar;

    return UserDataSummary(
      tables: tablesList.length,
      tableRows: tableRows,
      tasks: tasks,
      dates: dates,
      blocks: blocks,
      acts: acts,
      daily: daily,
      library: library,
      notes: notesCount,
      timelineCustom: timelineCustom,
      focusSessions: focusSessions,
      focusTasks: focusTasks,
      shopItems: shopItems,
      memos: memos,
      zikrTotal: zikrTotal,
      zikrCustom: zikrCustom,
      hasProfile: hasProfile,
    );
  }

  /// Paketda birorta ham haqiqiy foydalanuvchi ma'lumoti bormi?
  static bool hasUserData(Map<String, dynamic>? pack) => summarize(pack).hasAny;

  /// `home-timeline` ichidan standart bajarilmagan 5 namozdan tashqari elementlarni sanaydi.
  static int countCustomTimelineItems(Object? raw) {
    final list = _decodeList(raw);
    if (list == null || list.isEmpty) return 0;
    var count = 0;
    for (final item in list) {
      if (item is! Map) continue;
      final id = item['id']?.toString() ?? '';
      final isPrayer = item['isPrayer'] == true || defaultPrayerIds.contains(id);
      final done = item['done'] == true;
      final skipped = item['skipped'] == true;
      final hasNote = (item['note']?.toString() ?? '').trim().isNotEmpty;
      final hasCustomRepeat = item['repeat'] != null &&
          item['repeat'] != 'daily' &&
          item['repeat'] != '';
      final isUntouchedDefaultPrayer = isPrayer &&
          defaultPrayerIds.contains(id) &&
          !done &&
          !skipped &&
          !hasNote &&
          _asInt(item['dur']) <= 0 &&
          (item['rem'] == null || _asInt(item['rem']) < 0) &&
          !hasCustomRepeat;
      if (!isUntouchedDefaultPrayer) count++;
    }
    return count;
  }

  static bool _isDefaultEmptyZikrItem(Map item, int listLen) {
    final name = (item['name'] ?? item['n'] ?? item['t'] ?? '').toString().trim().toLowerCase();
    final count = _asInt(item['count'] ?? item['c']);
    final total = _asInt(item['total'] ?? item['tot']);
    if (count > 0 || total > 0) return false;
    if (listLen == 1 && (name.isEmpty || name == 'zikr' || name == 'subhanallah')) {
      return true;
    }
    return false;
  }

  static int _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? 0;
    return 0;
  }

  static Map<String, dynamic>? _decodeMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.cast<String, dynamic>();
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) return d.cast<String, dynamic>();
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  static List<dynamic>? _decodeList(Object? raw) {
    if (raw is List) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is List) return d;
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}
