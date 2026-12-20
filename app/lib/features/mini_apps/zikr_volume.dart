import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native_bridge/native_channel.dart';

/// "Ovoz tugmasi x3 = zikr rejimi" sozlamasi. Holat native tomonda saqlanadi.
class ZikrVolNotifier extends StateNotifier<bool> {
  final NativeChannel _native;
  ZikrVolNotifier(this._native) : super(false) {
    pull();
  }

  Future<void> pull() async {
    final v = await _native.zkGet();
    if (mounted) state = v;
  }

  Future<void> setOn(bool on) async {
    state = on;
    await _native.zkSet(on);
  }
}

final zikrVolProvider = StateNotifierProvider<ZikrVolNotifier, bool>(
  (ref) => ZikrVolNotifier(ref.read(nativeChannelProvider)),
);
