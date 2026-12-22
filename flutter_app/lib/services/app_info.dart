import 'package:package_info_plus/package_info_plus.dart';

class AppVersion {
  const AppVersion(this.version, this.build);

  final String version;
  final String build;

  String get label => '$version (compilation $build)';
}

/// Numéro de version de l'application installée.
abstract class AppInfo {
  Future<AppVersion> version();
}

class PackageAppInfo implements AppInfo {
  const PackageAppInfo();

  @override
  Future<AppVersion> version() async {
    final info = await PackageInfo.fromPlatform();
    return AppVersion(info.version, info.buildNumber);
  }
}

class UnknownAppInfo implements AppInfo {
  const UnknownAppInfo();

  @override
  Future<AppVersion> version() async => const AppVersion('?', '?');
}
