// Profil yutuqlari (nishonlar). Hammasi mahalliy statistikadan hisoblanadi.
import 'package:flutter/material.dart';
import 'xp_engine.dart';

class Achievement {
  final String id, name, hint, group, unit;
  final IconData icon;
  final double goal;
  final double Function(XpSummary s, int friends) value;
  const Achievement(this.id, this.group, this.name, this.hint, this.icon, this.goal, this.unit, this.value);

  double progress(XpSummary s, int friends) => (value(s, friends) / goal).clamp(0.0, 1.0).toDouble();
  bool done(XpSummary s, int friends) => value(s, friends) >= goal;

  String progressText(XpSummary s, int friends) {
    final v = value(s, friends);
    final shown = unit == 'soat' ? (v * 10).floor() / 10 : v.floor();
    final g = goal == goal.roundToDouble() ? goal.toInt() : goal;
    return '$shown / $g $unit';
  }
}

double _sessions(XpSummary s, int f) => s.sessionCount.toDouble();
double _hours(XpSummary s, int f) => s.totalHours;
double _streak(XpSummary s, int f) => s.longestStreak.toDouble();
double _bestDayH(XpSummary s, int f) => s.bestDayMinutes / 60;
double _longest(XpSummary s, int f) => s.longestSession.toDouble();
double _xp(XpSummary s, int f) => s.totalXp.toDouble();
double _goalDays(XpSummary s, int f) => s.goalDays.toDouble();
double _early(XpSummary s, int f) => s.earlyBird ? 1 : 0;
double _friends(XpSummary s, int f) => f.toDouble();

const kAchievementGroups = ['Seanslar', 'Fokus soatlari', 'Seriya (streak)', 'Rekordlar', 'Darajalar', 'Boshqa'];

final kAchievements = <Achievement>[
  // Seanslar
  Achievement('ses1', 'Seanslar', 'Birinchi qadam', '1 ta fokus seansini tugating', Icons.flag_rounded, 1, 'seans', _sessions),
  Achievement('ses10', 'Seanslar', 'Odatga aylanmoqda', '10 ta seans tugating', Icons.repeat_rounded, 10, 'seans', _sessions),
  Achievement('ses50', 'Seanslar', 'Qat’iyatli', '50 ta seans tugating', Icons.track_changes_rounded, 50, 'seans', _sessions),
  Achievement('ses100', 'Seanslar', 'Yuz seans', '100 ta seans tugating', Icons.military_tech_rounded, 100, 'seans', _sessions),
  Achievement('ses500', 'Seanslar', 'Sabr egasi', '500 ta seans tugating', Icons.workspace_premium_rounded, 500, 'seans', _sessions),
  // Fokus soatlari
  Achievement('h1', 'Fokus soatlari', 'Birinchi soat', 'Jami 1 soat fokus qiling', Icons.timer_rounded, 1, 'soat', _hours),
  Achievement('h10', 'Fokus soatlari', 'O’n soat', 'Jami 10 soat fokus qiling', Icons.hourglass_bottom_rounded, 10, 'soat', _hours),
  Achievement('h50', 'Fokus soatlari', 'Ellik soat', 'Jami 50 soat fokus qiling', Icons.bolt_rounded, 50, 'soat', _hours),
  Achievement('h100', 'Fokus soatlari', '100 soat fokus', 'Jami 100 soat fokus qiling', Icons.emoji_events_rounded, 100, 'soat', _hours),
  Achievement('h250', 'Fokus soatlari', 'Mohir qo’l', 'Jami 250 soat fokus qiling', Icons.auto_awesome_rounded, 250, 'soat', _hours),
  Achievement('h500', 'Fokus soatlari', 'Fokus ustasi', 'Jami 500 soat fokus qiling', Icons.diamond_rounded, 500, 'soat', _hours),
  // Seriya
  Achievement('st3', 'Seriya (streak)', 'Uch kunlik seriya', 'Kunlik maqsadni 3 kun ketma-ket bajaring', Icons.local_fire_department_rounded, 3, 'kun', _streak),
  Achievement('st7', 'Seriya (streak)', '7 kun streak', 'Kunlik maqsadni 7 kun ketma-ket bajaring', Icons.whatshot_rounded, 7, 'kun', _streak),
  Achievement('st14', 'Seriya (streak)', 'Ikki hafta', 'Kunlik maqsadni 14 kun ketma-ket bajaring', Icons.rocket_launch_rounded, 14, 'kun', _streak),
  Achievement('st30', 'Seriya (streak)', 'Oylik streak', 'Kunlik maqsadni 30 kun ketma-ket bajaring', Icons.calendar_month_rounded, 30, 'kun', _streak),
  Achievement('st100', 'Seriya (streak)', 'Yuz kunlik seriya', 'Kunlik maqsadni 100 kun ketma-ket bajaring', Icons.stars_rounded, 100, 'kun', _streak),
  // Rekordlar
  Achievement('bd2', 'Rekordlar', 'Oqim kuni', 'Bir kunda 2 soat fokus qiling', Icons.waves_rounded, 2, 'soat', _bestDayH),
  Achievement('bd4', 'Rekordlar', 'Kuchli kun', 'Bir kunda 4 soat fokus qiling', Icons.trending_up_rounded, 4, 'soat', _bestDayH),
  Achievement('bd8', 'Rekordlar', 'Titan kun', 'Bir kunda 8 soat fokus qiling', Icons.landscape_rounded, 8, 'soat', _bestDayH),
  Achievement('ls60', 'Rekordlar', 'Bir soatlik sessiya', 'Bitta sessiyada 60 daqiqa fokus qiling', Icons.schedule_rounded, 60, 'daq', _longest),
  Achievement('ls90', 'Rekordlar', 'Chuqur fokus', 'Bitta sessiyada 90 daqiqa fokus qiling', Icons.psychology_rounded, 90, 'daq', _longest),
  Achievement('ls120', 'Rekordlar', 'Marafonchi', 'Bitta sessiyada 120 daqiqa fokus qiling', Icons.directions_run_rounded, 120, 'daq', _longest),
  // Darajalar
  Achievement('lv1', 'Darajalar', 'Sabrli', '300 ball to’plang', Icons.spa_rounded, 300, 'ball', _xp),
  Achievement('lv2', 'Darajalar', 'Mohir', '1500 ball to’plang', Icons.star_rounded, 1500, 'ball', _xp),
  Achievement('lv3', 'Darajalar', 'Ustoz', '6000 ball to’plang', Icons.school_rounded, 6000, 'ball', _xp),
  // Boshqa
  Achievement('gd10', 'Boshqa', 'Maqsadli', 'Kunlik maqsadni jami 10 kun bajaring', Icons.task_alt_rounded, 10, 'kun', _goalDays),
  Achievement('gd50', 'Boshqa', 'Izchil', 'Kunlik maqsadni jami 50 kun bajaring', Icons.verified_rounded, 50, 'kun', _goalDays),
  Achievement('early', 'Boshqa', 'Erta tong', 'Soat 06:00 dan oldin fokus boshlang', Icons.wb_twilight_rounded, 1, 'marta', _early),
  Achievement('fr1', 'Boshqa', 'Birinchi do’st', 'Reytingga 1 ta do’st qo’shing', Icons.person_add_alt_1_rounded, 1, 'do’st', _friends),
  Achievement('fr5', 'Boshqa', 'Do’stlar davrasi', 'Reytingga 5 ta do’st qo’shing', Icons.groups_rounded, 5, 'do’st', _friends),
];
