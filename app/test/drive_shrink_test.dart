import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/drive_sync.dart';

Map<String, dynamic> _pack(int rows) => {
      'data': {
        'tb': {
          'tables': [
            {'rows': List.generate(rows, (i) => i)}
          ]
        }
      }
    };

void main() {
  test('oddiy o\'zgarish tasdiq so\'ramaydi', () {
    expect(DriveSyncService.unsafeShrink(_pack(25), _pack(30)), isNull);
  });

  test('yarmidan ko\'p qator o\'chsa tasdiq so\'raladi', () {
    expect(DriveSyncService.unsafeShrink(_pack(5), _pack(30)), isNotNull);
  });

  test('bo\'sh nusxa Drive\'ni o\'zicha bosmaydi', () {
    expect(DriveSyncService.unsafeShrink({'data': <String, dynamic>{}}, _pack(3)), isNotNull);
  });
}
