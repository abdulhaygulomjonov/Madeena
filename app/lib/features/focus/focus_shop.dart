// Do'kon, Nishonlar (+ rang temalari) va Personaj tanlash sahifalari.
import '../../core/widgets/tappable.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../promo/promo_dialog.dart';
import 'focus_data.dart';
import 'focus_store.dart';
import 'focus_widgets.dart';
import '../../app/l10n/strings_ui.dart';

class ShopItem {
  final String key, name, image, big;
  final int price, earnHours;
  final String kind; // c | i | d
  const ShopItem(this.key, this.name, this.image, this.big, this.price, this.kind, [this.earnHours = 0]);
}

ShopItem shopCostume(int i) {
  final c = 'h${i + 1}';
  return ShopItem('c:$c', 'Qalb · ${kCostumes[i]}', charAsset(c), charAsset(c), kCostumePrices[i], 'c', kEarnHours[c] ?? 0);
}

ShopItem shopIsland(int i) {
  final x = kFocusIslands[i];
  return ShopItem('i:$i', x.name, x.thumb, x.image, x.price, 'i');
}

ShopItem shopDecor(Decor d) =>
    ShopItem(d.id, d.name, 'assets/img/decor/${d.id}.webp', 'assets/img/decor/${d.id}.webp', d.price, 'd');

/// Narsa oynasi: sotib olish yoki kiyish/tanlash.
Future<void> showShopItem(BuildContext context, ShopItem it) {
  return showFocusDialog<void>(context, (ctx) {
    return Consumer(builder: (ctx, ref, _) {
      final f = ref.watch(focusProvider);
      final t = ctx.tokens;
      final has = f.owns(it.key);
      final balance = f.balance;
      final close = FocusButton('Yopish', kind: BtnKind.ghost, onTap: () => Navigator.pop(ctx));
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(it.big, width: 170, height: 170),
        dialogTitle(it.name),
        if (has) ...[
          Text('Bu ${it.kind == 'c' ? 'kiyim' : it.kind == 'i' ? 'orol' : 'bezak'} sizniki.'),
          if (it.kind != 'd')
            FocusButton(it.kind == 'c' ? 'Kiyish' : 'Tanlash', onTap: () {
              if (it.kind == 'c') {
                f.setCharacter(it.key.substring(2));
              } else {
                f.setIsland(int.parse(it.key.substring(2)));
              }
              Navigator.pop(ctx);
            }),
        ] else if (it.earnHours > 0) ...[
          Text('Fokus bilan olinadi: ${it.earnHours} soat'),
          Text('Hozircha: ${(f.totalMinutes / 6).floor() / 10} soat · sotib olib bo’lmaydi',
              style: TextStyle(color: t.mu, fontSize: 13)),
        ] else ...[
          Text('★ ${it.price} yulduz', style: TextStyle(color: t.gold, fontWeight: FontWeight.w800)),
          Text('Sizda: $balance yulduz${balance >= it.price ? '' : ' · yana ${it.price - balance} kerak'}',
              style: TextStyle(color: t.mu, fontSize: 13)),
          FocusButton('Sotib olish', onTap: balance >= it.price ? () => f.buy(it.key, it.price) : null),
        ],
        close,
      ]);
    });
  });
}

enum FocusPage { shop, badges, chars }

/// app.dart chaqiruvi bilan mos: 0 = do'kon, 1 = nishonlar, 2 = personajlar.
void showStoreModal(BuildContext context, WidgetRef ref, {int initialTab = 0}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => FocusPageView(page: FocusPage.values[initialTab])),
  );
}

class FocusPageView extends ConsumerStatefulWidget {
  final FocusPage page;
  const FocusPageView({super.key, required this.page});

  @override
  ConsumerState<FocusPageView> createState() => _FocusPageViewState();
}

class _FocusPageViewState extends ConsumerState<FocusPageView> {
  int _tab = 0;
  static const _tabs = ['Kiyimlar', 'Orollar', 'Bezaklar', 'Faqat Pro'];
  static const _hints = [
    'Qalb personajiga yangi kiyimlar sotib oling.',
    'Fokus orollarini yulduzlarga sotib oling.',
    'Yulduzlarga bog’ uchun bezaklar sotib oling.',
    'Bog’ uchun maxsus bezaklar.',
  ];

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(focusProvider);
    final t = context.tokens;
    final got = kFocusBadges.where((b) => f.stats.value(b.metric) >= b.goal).length;
    final (title, counter) = switch (widget.page) {
      FocusPage.shop => ('Do’kon', '★ ${f.balance}'),
      FocusPage.badges => ('Nishonlar', '$got / ${kFocusBadges.length}'),
      FocusPage.chars => ('Personaj tanlash', null),
    };
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.ac,
        foregroundColor: t.onAc,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (counter != null)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: t.onAc.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
                child: Text(counter, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
      body: CustomScrollView(
        key: ValueKey(_tab),
        slivers: [
          ...switch (widget.page) {
            FocusPage.shop => _shop(f),
            FocusPage.badges => _badges(f),
            FocusPage.chars => [
                _hint('Tanlangan personaj Fokus sahifasida orolda ko’rinadi.'),
                _group('Qalb', '${kCostumes.length} ta'),
                _grid(kCostumes.length, (i) => _charTile(f, i)),
              ],
          },
          SliverToBoxAdapter(child: SizedBox(height: 30 + MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }

  Widget _hint(String s) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        sliver: SliverToBoxAdapter(child: Text(s, style: TextStyle(color: context.tokens.mu, fontSize: 13.5, height: 1.4))),
      );

  Widget _group(String a, String b) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
        sliver: SliverToBoxAdapter(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(a, style: TextStyle(color: context.tokens.tx, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(b, style: TextStyle(color: context.tokens.mu, fontSize: 13.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _grid(int count, Widget Function(int) item) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: (MediaQuery.sizeOf(context).width - 52) / 3 + MediaQuery.textScalerOf(context).scale(72),
          ),
          delegate: SliverChildBuilderDelegate((_, i) => item(i), childCount: count),
        ),
      );

  Widget _box({required List<Widget> children, required VoidCallback onTap, bool on = false, bool locked = false}) {
    final t = context.tokens;
    return Tappable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: on ? Color.alphaBlend(t.ac.withValues(alpha: .10), t.card) : t.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? t.ac : t.bd, width: on ? 1.5 : 1),
        ),
        child: Stack(fit: StackFit.expand, children: [
          Column(children: children),
          if (locked) Positioned(top: 0, right: 0, child: FocusIcon(FocusGlyph.lock, size: 15, color: t.tx.withValues(alpha: .5))),
        ]),
      ),
    );
  }

  Widget _name(String s) => Text(s,
      maxLines: 2,
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.tokens.tx, fontSize: 12.5, height: 1.15, fontWeight: FontWeight.w700));

  Widget _price(ShopItem it) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(color: t.gold.withValues(alpha: .26), borderRadius: BorderRadius.circular(8)),
      child: Text(it.earnHours > 0 ? '${it.earnHours} soat' : '★ ${it.price}',
          style: TextStyle(color: t.tx, fontSize: 12.5, fontWeight: FontWeight.w800)),
    );
  }

  Widget _image(String path, {double opacity = 1}) =>
      Expanded(child: Opacity(opacity: opacity, child: Image.asset(path, cacheWidth: 320)));

  Widget _itemTile(FocusStore f, ShopItem it) {
    final has = f.owns(it.key);
    return _box(
      locked: !has,
      on: has,
      onTap: () => showShopItem(context, it),
      children: [
        _image(it.image, opacity: has ? 1 : .55),
        _name(it.name),
        if (has)
          Text(UiStr.sOlingan, style: TextStyle(color: context.tokens.ac, fontSize: 12, fontWeight: FontWeight.w800))
        else
          _price(it),
      ],
    );
  }

  Widget _charTile(FocusStore f, int i) {
    final it = shopCostume(i);
    final c = 'h${i + 1}';
    final has = f.owns(it.key);
    return _box(
      locked: !has,
      on: f.character == c,
      onTap: () async {
        if (!has) await showShopItem(context, it);
        f.setCharacter(c);
      },
      children: [_image(it.image, opacity: has ? 1 : .55), _name(kCostumes[i]), if (!has) _price(it)],
    );
  }

  List<Widget> _shop(FocusStore f) {
    final t = context.tokens;
    final items = switch (_tab) {
      0 => [for (var i = 0; i < kShopCostumes; i++) shopCostume(i)],
      1 => [for (var i = 0; i < kFocusIslands.length; i++) shopIsland(i)],
      _ => [for (final d in kDecor) if (d.pro == (_tab == 3)) shopDecor(d)],
    };
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        sliver: SliverToBoxAdapter(
          child: Column(children: [
            FocusButton('🎟 Promo kod', kind: BtnKind.outline, onTap: () async {
              await showPromoDialog(context, ref);
              f.refresh();
            }),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: t.bd, borderRadius: BorderRadius.circular(99)),
              child: Row(children: [
                for (var i = 0; i < _tabs.length; i++)
                  Expanded(
                    child: Tappable(minTap: true, 
                      selected: _tab == i,
                      onTap: () => setState(() => _tab = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _tab == i ? t.card : null, borderRadius: BorderRadius.circular(99)),
                        child: FittedBox(
                          child: Text(_tabs[i],
                              style: TextStyle(color: _tab == i ? t.tx : t.mu, fontSize: 14, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
      _hint('Fokus qilganingiz sari yulduz yig’iladi: 1 daqiqa = 1 yulduz. ${_hints[_tab]}'),
      _group(_tabs[_tab], '${items.length} ta'),
      _grid(items.length, (i) => _itemTile(f, items[i])),
      if (_tab == 0) ...[
        _group('Fokus bilan olinadi', '${kCostumes.length - kShopCostumes} ta'),
        _hint('Sotilmaydi. Fokus soatlaringiz yig’ilgani sari o’zi ochiladi.'),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
        _grid(kCostumes.length - kShopCostumes, (i) => _itemTile(f, shopCostume(kShopCostumes + i))),
      ],
    ];
  }

  List<Widget> _badges(FocusStore f) {
    final t = context.tokens;
    final stats = f.stats;
    String progress(FocusBadge b) {
      final v = stats.value(b.metric);
      return '${b.unit == 'soat' ? (v * 10).floor() / 10 : v.floor()} / ${b.goal} ${b.unit}';
    }

    const grey = ColorFilter.matrix([
      .2126, .7152, .0722, 0, 0, //
      .2126, .7152, .0722, 0, 0, //
      .2126, .7152, .0722, 0, 0, //
      0, 0, 0, 1, 0,
    ]);
    Widget art(int i, bool ok) {
      final img = Image.asset('assets/img/badges/h${i + 1}.webp');
      return ok ? img : Opacity(opacity: .36, child: ColorFiltered(colorFilter: grey, child: img));
    }

    final got = kFocusBadges.where((b) => stats.value(b.metric) >= b.goal).length;
    final themes = [('std', 'Standart', const Color(0xFF1B4D3E)), ...kColorThemes];
    return [
      _hint('Fokus seanslari bilan nishonlar ochiladi.'),
      _group('Qalb nishonlari', '$got / ${kFocusBadges.length}'),
      _grid(kFocusBadges.length, (i) {
        final b = kFocusBadges[i];
        final ok = stats.value(b.metric) >= b.goal;
        return _box(
          onTap: () => showFocusDialog<void>(context, (ctx) {
            return Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox.square(dimension: 150, child: art(i, ok)),
              dialogTitle(b.name),
              Text(b.hint, style: TextStyle(color: t.mu)),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: min(1.0, stats.value(b.metric) / b.goal),
                minHeight: 8,
                color: t.ac,
                backgroundColor: t.bd,
                borderRadius: BorderRadius.circular(99),
              ),
              const SizedBox(height: 6),
              Text(ok ? 'Bu nishon olingan' : progress(b), style: TextStyle(color: t.mu, fontSize: 13)),
              FocusButton('Yopish', onTap: () => Navigator.pop(ctx)),
            ]);
          }),
          children: [
            Expanded(child: art(i, ok)),
            _name(b.name),
            Text(ok ? 'Olingan' : progress(b), style: TextStyle(color: ok ? t.ac : t.mu, fontSize: 12)),
          ],
        );
      }),
      _group('Temalar', '${themes.length} ta'),
      _hint('Ilova rangini tanlang. Yorug’/qorong’u rejim o’zgarmaydi.'),
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      _grid(themes.length, (i) {
        final th = themes[i];
        final on = f.colorTheme == th.$1;
        return _box(
          on: on,
          onTap: () => f.setColorTheme(th.$1),
          children: [
            Expanded(
              child: Center(
                child: Container(width: 44, height: 44, decoration: BoxDecoration(color: th.$3, shape: BoxShape.circle)),
              ),
            ),
            _name(on ? '${th.$2} ✓' : th.$2),
          ],
        );
      }),
    ];
  }

}
