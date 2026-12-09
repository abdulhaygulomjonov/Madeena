import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/native_bridge/native_channel.dart';

class AppsScreen extends ConsumerWidget {
  const AppsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final native = ref.read(nativeChannelProvider);

    final items = <_AppTileData>[
      _AppTileData(
        'Tibbul qulub',
        Icons.public_rounded,
        () => native.openSite('https://abdulhaygulomjonov.github.io/Tibbul-qulub/'),
      ),
      _AppTileData(
        'Ibn Sino Academy',
        Icons.school_outlined,
        () => native.openSite('https://abdulhaygulomjonov.github.io/ibn-sina-academy/'),
      ),
    ];

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.95,
      ),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final item = items[idx];
        return GestureDetector(
          onTap: item.onTap,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.bd),
              boxShadow: t.cardShadow,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: t.wsel,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(item.icon, color: t.ac, size: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AppTileData {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  const _AppTileData(this.title, this.icon, this.onTap);
}
