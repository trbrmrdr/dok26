import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/watch_device_rules.dart';
import 'package:watch_guard_flutter/core/models/watch_diagnostics.dart';

void main() {
  test('source matching keeps watch adapter channels separate', () {
    expect(
      WatchDiagnostics.sourceMatchesAdapter(
        'haylou_fitcloud_sdk',
        'haylou_fitcloud_sdk',
      ),
      isTrue,
    );
    expect(
      WatchDiagnostics.sourceMatchesAdapter('zepp_app_sdk', 'zepp_app_sdk'),
      isTrue,
    );
    expect(
      WatchDiagnostics.sourceMatchesAdapter(
        'xiaomi_wearable_sdk',
        'xiaomi_wearable_sdk',
      ),
      isTrue,
    );
    expect(
      WatchDiagnostics.sourceMatchesAdapter(
        'android_health_layer',
        'health_layer',
      ),
      isTrue,
    );
    expect(
      WatchDiagnostics.sourceMatchesAdapter(
        'android_ble_metrics',
        'vendor_sdk',
      ),
      isTrue,
    );
    expect(
      WatchDiagnostics.sourceMatchesAdapter(
        'android_health_layer',
        'haylou_fitcloud_sdk',
      ),
      isFalse,
    );
    expect(
      WatchDiagnostics.sourceMatchesAdapter(
        'android_ble_metrics',
        'zepp_app_sdk',
      ),
      isFalse,
    );
  });

  test('latestIso returns the latest parseable timestamp', () {
    expect(
      WatchDiagnostics.latestIso(<String>[
        '2026-04-30T04:00:00.000Z',
        '',
        '2026-04-30T04:15:00.000Z',
        '2026-04-30T03:59:00.000Z',
      ]),
      '2026-04-30T04:15:00.000Z',
    );
  });

  test('watch device rules recognize Haylou and Xiaomi identities', () {
    expect(
      WatchDeviceRules.isHaylouFitCloudIdentity(
        watchModel: 'HAYLOU RT',
        bluetoothName: 'LS05s',
        companionApp: 'Haylou Fun',
      ),
      isTrue,
    );
    expect(
      WatchDeviceRules.isXiaomiCompanionIdentity(
        watchModel: 'Redmi Watch 5',
        bluetoothName: 'Redmi Watch',
        companionApp: 'Mi Fitness',
      ),
      isTrue,
    );
    expect(
      WatchDeviceRules.isHaylouFitCloudIdentity(
        watchModel: 'Redmi Watch 5',
        bluetoothName: 'Redmi Watch',
        companionApp: 'Mi Fitness',
      ),
      isFalse,
    );
  });

  test('Haylou Health Connect fallback accepts only Haylou sources', () {
    expect(
      WatchDeviceRules.isHaylouFitCloudHealthSource(
        sourcePackageName: 'com.yingsheng.hayloufun',
        sourceLabel: 'Haylou Fun',
      ),
      isTrue,
    );
    expect(
      WatchDeviceRules.isHaylouFitCloudHealthSource(
        sourcePackageName: 'com.xiaomi.wearable',
        sourceLabel: 'Mi Fitness',
      ),
      isFalse,
    );
    expect(
      WatchDeviceRules.isHaylouFitCloudHealthSource(
        sourcePackageName: null,
        sourceLabel: null,
        sampleSourcePackageNames: const <String?>[
          'com.yingsheng.hayloufun',
        ],
        sampleSourceLabels: const <String?>['Haylou Fun'],
      ),
      isTrue,
    );
  });

  test('Zepp Health Connect route accepts only Zepp and Amazfit sources', () {
    expect(
      WatchDeviceRules.isZeppHealthSource(
        sourcePackageName: 'com.huami.watch.hmwatchmanager',
        sourceLabel: 'Zepp',
      ),
      isTrue,
    );
    expect(
      WatchDeviceRules.isZeppHealthSource(
        sourcePackageName: null,
        sourceLabel: null,
        sampleSourcePackageNames: const <String?>[
          'com.huami.watch.hmwatchmanager',
        ],
        sampleSourceLabels: const <String?>['Amazfit'],
      ),
      isTrue,
    );
    expect(
      WatchDeviceRules.isZeppHealthSource(
        sourcePackageName: 'com.xiaomi.wearable',
        sourceLabel: 'Mi Fitness',
      ),
      isFalse,
    );
    expect(
      WatchDeviceRules.isZeppHealthSource(
        sourcePackageName: 'com.yingsheng.hayloufun',
        sourceLabel: 'Haylou Fun',
      ),
      isFalse,
    );
  });
}
