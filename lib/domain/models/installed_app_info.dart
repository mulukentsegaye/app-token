import 'dart:typed_data';

class InstalledAppInfo {
  const InstalledAppInfo({
    required this.packageName,
    required this.appName,
    this.iconBytes,
  });

  final String packageName;
  final String appName;
  final Uint8List? iconBytes;

  factory InstalledAppInfo.fromChannelMap(Map<dynamic, dynamic> map) {
    final rawIcon = map['iconBytes'];
    Uint8List? bytes;
    if (rawIcon is Uint8List) {
      bytes = rawIcon;
    } else if (rawIcon is List<int>) {
      bytes = Uint8List.fromList(rawIcon);
    }

    return InstalledAppInfo(
      packageName: map['packageName'] as String? ?? '',
      appName: map['appName'] as String? ?? '',
      iconBytes: bytes,
    );
  }
}
