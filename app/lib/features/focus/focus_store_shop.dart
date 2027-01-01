// Bir kutubxona ichidagi extension: protected a'zo chaqiruvi ataylab.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
part of 'focus_store.dart';

extension FocusStoreShop on FocusStore {
  // ---- do'kon (1 daqiqa fokus = 1 yulduz) ----
  FocusWallet get _wallet => FocusWallet(_read('nd-shop'));
  void _saveWallet(FocusWallet w) => _sp.setString('nd-shop', jsonEncode(w.raw));
  List<String> get _owned => _wallet.owned;

  void _own(List<String> keys) {
    final wallet = _wallet;
    final own = wallet.owned;
    var changed = false;
    for (final k in keys) {
      if (!own.contains(k)) {
        own.add(k);
        changed = true;
      }
    }
    if (!changed) return;
    wallet.owned = own;
    _saveWallet(wallet);
  }

  bool owns(String key) {
    if (key.startsWith('c:')) {
      final need = kEarnHours[key.substring(2)];
      if (need != null && totalMinutes / 60 >= need) return true;
    }
    return _owned.contains(key);
  }

  int get balance {
    final wallet = _wallet;
    return max(0, totalMinutes + wallet.bonus - wallet.spent);
  }

  bool buy(String key, int price) {
    if (owns(key) || balance < price) return false;
    final wallet = _wallet;
    wallet.owned = [...wallet.owned, key];
    wallet.spent = wallet.spent + price;
    _saveWallet(wallet);
    notifyListeners();
    return true;
  }
}
