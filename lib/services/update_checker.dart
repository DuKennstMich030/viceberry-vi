import '../config/app_config.dart';
import 'update_fetch_io.dart' if (dart.library.html) 'update_fetch_web.dart';

const String kVersionSourceUrl =
    'https://raw.githubusercontent.com/DuKennstMich030/viceberry-vi/main/lib/config/app_config.dart';

enum UpdateStatus { upToDate, updateAvailable, ahead }

class UpdateResult {
  const UpdateResult(this.status, this.remoteVersion);

  final UpdateStatus status;
  final String remoteVersion;
}

/// Zerlegt `1.0.0-rc.1` in Kern (`[1,0,0]`) und Pre-Release-Flag.
({List<int> core, bool pre}) _parse(String version) {
  final parts = version.split(RegExp(r'[-+]'));
  final core = parts.first
      .split('.')
      .map((s) => int.tryParse(s) ?? 0)
      .toList(growable: true);
  while (core.length < 3) {
    core.add(0);
  }
  final pre = version.contains('-');
  return (core: core, pre: pre);
}

/// Negativ: [a] älter als [b].
int compareVersions(String a, String b) {
  final pa = _parse(a);
  final pb = _parse(b);
  for (var i = 0; i < 3; i++) {
    final diff = pa.core[i].compareTo(pb.core[i]);
    if (diff != 0) return diff;
  }
  if (pa.pre == pb.pre) return 0;
  return pa.pre ? -1 : 1;
}

/// Liest `appVersion` aus der `app_config.dart` auf `main` und vergleicht.
Future<UpdateResult> checkForUpdate() async {
  final source = await fetchUpdateText(kVersionSourceUrl);
  final match = RegExp(r"appVersion\s*=\s*'([^']+)'").firstMatch(source);
  if (match == null) {
    throw const FormatException('appVersion nicht gefunden');
  }
  final remote = match.group(1)!;
  final cmp = compareVersions(AppConfig.appVersion, remote);
  final status = cmp < 0
      ? UpdateStatus.updateAvailable
      : cmp == 0
          ? UpdateStatus.upToDate
          : UpdateStatus.ahead;
  return UpdateResult(status, remote);
}
