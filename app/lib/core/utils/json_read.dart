/// Tashqi (JSON) qiymatlarni xavfsiz o'qish: turi mos kelmasa xato o'rniga `null`.
String? asString(Object? v) => v is String ? v : null;
num? asNum(Object? v) => v is num ? v : null;
bool? asBool(Object? v) => v is bool ? v : null;
List<Object?>? asList(Object? v) => v is List ? v : null;
