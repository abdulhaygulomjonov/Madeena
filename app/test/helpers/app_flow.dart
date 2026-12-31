import 'dart:convert';

import 'package:madeena_app/features/home/timeline_item.dart';

/// Testlar uchun bitta bajarilmagan vazifadan iborat `home-timeline`.
String oneTask(String title) => jsonEncode([
      TimelineItem(id: 't1', section: 'dhuhr', title: title).toJson(),
    ]);
