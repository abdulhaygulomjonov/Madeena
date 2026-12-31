// Bir kutubxona ichidagi extension: protected a'zo chaqiruvi ataylab.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
part of 'focus_store.dart';

extension FocusStoreShop on FocusStore {
  // ---- do'kon (1 daqiqa fokus = 1 yulduz) ----
  List<String> get _owned => ((_read('nd-shop')['own'] as List?) ?? const []).map((e) => '$e').toList();

  void _own(List<String> keys) {
    final shop = _read('nd-shop');
    final own = _owned;
    var changed = false;
    for (final k in keys) {
      if (!own.contains(k)) {
        own.add(k);
        changed = true;
      }
    }
    if (!changed) return;
    shop['own'] = own;
    _sp.setString('nd-shop', jsonEncode(shop));
  }

  bool owns(String key) {
    if (key.startsWith('c:')) {
      final need = kEarnHours[key.substring(2)];
      if (need != null && totalMinutes / 60 >= need) return true;
    }
    return _owned.contains(key);
  }

  int get balance {
    final shop = _read('nd-shop');
    return max(0, totalMinutes + _int(shop['bonus']) - _int(shop['spent']));
  }

  bool buy(String key, int price) {
    if (owns(key) || balance < price) return false;
    final shop = _read('nd-shop');
    shop['own'] = [..._owned, key];
    shop['spent'] = _int(shop['spent']) + price;
    _sp.setString('nd-shop', jsonEncode(shop));
    notifyListeners();
    return true;
  }
}
