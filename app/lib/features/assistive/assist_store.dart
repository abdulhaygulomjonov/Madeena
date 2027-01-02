import '../../core/utils/json_read.dart';
import '../../core/models/keys.dart';
import '../../core/app_log.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native_bridge/native_channel.dart';

class AssistApp {
  final String pkg;
  final String name;
  const AssistApp(this.pkg, this.name);

  Map<String, String> toJson() => {K.p: pkg, K.n: name};

  static List<AssistApp> parseList(Object? raw) => [
        if (raw is List)
          for (final x in raw)
            if (x is Map && x[K.p] != null) AssistApp('${x[K.p]}', '${x[K.n] ?? x[K.p]}'),
      ];
}

class AssistState {
  final bool on;
  final int side; // 0 = chap, 1 = o'ng
  final double y; // ekran balandligiga nisbatan
  final List<AssistApp> fav;
  final bool native; // accessibility xizmati tugmani o'zi chizyapti
  final bool loaded;

  const AssistState({
    this.on = true,
    this.side = 1,
    this.y = 0.62,
    this.fav = const [],
    this.native = false,
    this.loaded = false,
  });

  AssistState copyWith({
    bool? on,
    int? side,
    double? y,
    List<AssistApp>? fav,
    bool? native,
    bool? loaded,
  }) =>
      AssistState(
        on: on ?? this.on,
        side: side ?? this.side,
        y: y ?? this.y,
        fav: fav ?? this.fav,
        native: native ?? this.native,
        loaded: loaded ?? this.loaded,
      );
}

/// Holat native tomonda (`FloatBtn`) saqlanadi: menyudagi "Tugmani yashirish"
/// va sudrab ko'chirish ilova yopiq paytda ham ishlaydi.
class AssistNotifier extends StateNotifier<AssistState> {
  final NativeChannel _native;
  AssistNotifier(this._native) : super(const AssistState());

  Future<void> pull() async {
    final raw = await _native.astGet();
    final active = await _native.astNative();
    if (!mounted) return;
    var next = state.copyWith(native: active, loaded: true);
    try {
      final o = jsonDecode(raw) as Map<String, Object?>;
      if (o[K.init] == 1) {
        next = next.copyWith(
          on: o[K.on] != false,
          side: o[K.side] == 0 ? 0 : 1,
          y: asNum(o[K.y])?.toDouble() ?? 0.62,
          fav: AssistApp.parseList(o[K.fav]),
        );
      }
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'assist_store');
      // Android bo'lmagan muhit: standart holat qoladi.
    }
    final same = next.on == state.on &&
        next.side == state.side &&
        next.y == state.y &&
        next.native == state.native &&
        next.loaded == state.loaded &&
        listEquals(
          next.fav.map((e) => e.pkg).toList(),
          state.fav.map((e) => e.pkg).toList(),
        );
    if (!same) state = next;
  }

  Future<void> setOn(bool on) async {
    state = state.copyWith(on: on);
    await _native.astSet(jsonEncode({K.on: on}));
    await pull();
  }

  Future<void> setPosition(int side, double y) async {
    state = state.copyWith(side: side, y: y);
    await _native.astSet(jsonEncode({K.side: side, K.y: y}));
  }

  Future<void> setFav(List<AssistApp> fav) async {
    state = state.copyWith(fav: fav);
    await _native.astSet(jsonEncode({K.fav: fav.map((e) => e.toJson()).toList()}));
  }
}

final assistProvider = StateNotifierProvider<AssistNotifier, AssistState>(
  (ref) => AssistNotifier(ref.watch(nativeChannelProvider)),
);
