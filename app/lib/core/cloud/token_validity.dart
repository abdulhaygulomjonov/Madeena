/// Auth token yaroqliligini tekshirish uchun yagona pure helper.
bool isAuthTokenValid(String? token, DateTime? expiry, {DateTime? now, Duration margin = const Duration(seconds: 60)}) {
  if (token == null || token.isEmpty || expiry == null) return false;
  return (now ?? DateTime.now()).isBefore(expiry.subtract(margin));
}
