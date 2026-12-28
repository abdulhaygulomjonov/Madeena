// Profil: yutuqlar (nishonlar) bo'limi.
import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';
import 'achievements.dart';
import 'profile_widgets.dart';
import 'xp_engine.dart';

class AchievementsSection extends StatelessWidget {
  final XpSummary summary;
  final int friends;
  const AchievementsSection({super.key, required this.summary, required this.friends});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final got = kAchievements.where((a) => a.done(summary, friends)).length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: profileCardDeco(t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.emoji_events_rounded, color: t.gold, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Ochilgan: $got / ${kAchievements.length}',
                  style: TextStyle(color: t.tx, fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: got / kAchievements.length,
              minHeight: 8,
              backgroundColor: t.bd,
              valueColor: AlwaysStoppedAnimation(t.gold),
            ),
          ),
          for (final g in kAchievementGroups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
              child: Text(g, style: TextStyle(color: t.mu, fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.3)),
            ),
            LayoutBuilder(builder: (context, c) {
              const gap = 10.0;
              final w = (c.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final a in kAchievements.where((a) => a.group == g))
                    SizedBox(width: w, child: _AchievementTile(a, summary, friends)),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  final Achievement a;
  final XpSummary s;
  final int friends;
  const _AchievementTile(this.a, this.s, this.friends);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final done = a.done(s, friends);
    final color = done ? t.gold : t.mu;
    return Semantics(
      label: '${a.name}. ${a.hint}. ${done ? 'Ochilgan' : a.progressText(s, friends)}',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: done ? t.gold.withValues(alpha: 0.12) : t.bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: done ? t.gold.withValues(alpha: 0.6) : t.bd),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: done ? 0.22 : 0.12),
              ),
              child: Icon(done ? a.icon : Icons.lock_outline_rounded, color: color, size: 20),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                a.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: done ? t.tx : t.mu, fontWeight: FontWeight.w800, fontSize: 13.5, height: 1.15),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(a.hint, style: TextStyle(color: t.mu, fontSize: 11.5, height: 1.3)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: a.progress(s, friends),
              minHeight: 6,
              backgroundColor: t.bd,
              valueColor: AlwaysStoppedAnimation(done ? t.gold : t.ac),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            done ? 'Ochilgan ✓' : a.progressText(s, friends),
            style: TextStyle(color: done ? t.gold : t.mu, fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ]),
      ),
    );
  }
}
