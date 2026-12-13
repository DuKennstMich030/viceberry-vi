import 'package:flutter_test/flutter_test.dart';

import 'package:palmgrid_guide/services/progress_sync_service.dart';

void main() {
  Map<String, Object?> settings() => <String, Object?>{
        'playerName': 'Leonida',
        'fieldNotes': '',
        'characterFocus': 'both',
        'hubAccentTheme': 'viceSunsetPink',
        'clipModeEnabled': false,
        'hapticsEnabled': true,
        'soundEnabled': true,
        'maxStoryChapter': 1,
        'maxSpoilerTier': 1,
        'storyMysteryMode': false,
        'activeCategoryMask': 0,
        'mapHideCompleted': false,
        'languageCode': 'de',
        'plateText': 'VICE 030',
        'plateDesign': 'viceSunset',
        'savedTuningPresets': <String>[],
        'activeTuningPreset': null,
      };

  test('round-trips completed pins and settings', () {
    final code = ProgressSyncPayload.encode(
      completedPoiIds: const <String>['poi_b', 'poi_a', 'poi_a'],
      settings: settings(),
    );

    final payload = ProgressSyncPayload.decode(code);

    expect(payload.completedPoiIds, <String>['poi_a', 'poi_b']);
    expect(payload.settings['playerName'], 'Leonida');
    expect(payload.settings['plateText'], 'VICE 030');
  });

  test('rejects malformed or unsupported progress codes', () {
    expect(
      () => ProgressSyncPayload.decode('not a valid base64 code'),
      throwsA(isA<FormatException>()),
    );

    final unsupportedCode = ProgressSyncPayload.encode(
      completedPoiIds: const <String>[],
      settings: <String, Object?>{
        ...settings(),
        'activeCategoryMask': -1,
      },
    );
    expect(
      () => ProgressSyncPayload.decode(unsupportedCode),
      throwsA(isA<FormatException>()),
    );
  });
}
