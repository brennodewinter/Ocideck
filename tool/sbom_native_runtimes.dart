part of 'sbom_build.dart';

const nativeReleasePath = 'sbom/native-release.json';
const _webRtcFork = 'third_party/flutter_webrtc';
const _openCvSource = 'https://github.com/opencv/opencv';
const _webRtcSource = 'https://webrtc.googlesource.com/src';

typedef _NativeInventory = ({
  List<SbomComponent> components,
  Map<String, List<String>> wrapperEdges,
});

Map<String, dynamic> _readJsonObject(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

String _readWebRtcPin(String key) {
  final source = File(
    '$_webRtcFork/third_party/libwebrtc_version.ini',
  ).readAsStringSync();
  final matches = RegExp(
    '^$key[ \\t]*=[ \\t]*([^\\r\\n]+)',
    multiLine: true,
  ).allMatches(source).toList();
  if (matches.length != 1) {
    throw StateError('Expected a single build pin for WebRTC $key.');
  }
  return matches.single.group(1)!.trim();
}

_NativeInventory _verifiedNativeInventory(
  Map<String, Directory> roots,
  Map<String, dynamic> manifest,
) {
  final opencv = manifest['opencv'] as Map<String, dynamic>;
  final webrtc = manifest['webrtc'] as Map<String, dynamic>;
  final dartcv =
      loadYaml(
            File.fromUri(
              roots['dartcv4']!.uri.resolve('pubspec.yaml'),
            ).readAsStringSync(),
          )
          as YamlMap;
  final hooks = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
  if (dartcv['version'] != opencv['dartcv4Version'] ||
      dartcv['opencv_version'] != opencv['version']) {
    throw StateError(
      'Resolved dartcv4/OpenCV changed. Update and verify $nativeReleasePath.',
    );
  }
  _checkOpenCvOverrides(hooks['hooks']?['user_defines']?['dartcv4']);
  _verifyWebRtcPins(webrtc);
  final openCvComponents = _openCvComponents(opencv);
  final webRtcComponents = _webRtcComponents(webrtc);
  final xclip = _xclipComponent(
    manifest['xclip'] as Map<String, dynamic>,
    roots,
  );
  return (
    components: [...openCvComponents, ...webRtcComponents, xclip],
    wrapperEdges: {
      'dartcv4': [openCvComponents.first.ref],
      'flutter_webrtc': webRtcComponents.map((c) => c.ref).toList(),
      'quill_native_bridge_linux': [xclip.ref],
    },
  );
}

void _validateNativeFileOwners(
  Map<String, dynamic> manifest,
  Set<String> componentNames,
) {
  final targets = manifest['nativeFiles'] as Map<String, dynamic>;
  for (final target in const ['linux-x64', 'macos', 'windows-x64']) {
    final owners = targets[target] as Map<String, dynamic>;
    final seen = <String>{};
    for (final owner in owners.entries) {
      if (!componentNames.contains(owner.key) &&
          !owner.key.startsWith('system:') &&
          !owner.key.startsWith('toolchain:')) {
        throw StateError(
          'Unknown native SBOM owner "${owner.key}" on $target.',
        );
      }
      final paths = (owner.value as List).cast<String>();
      if (paths.isEmpty || paths.any((path) => !seen.add(path))) {
        throw StateError(
          'Empty or duplicate native file declaration for '
          '${owner.key} on $target.',
        );
      }
    }
  }
}

void _checkOpenCvOverrides(Object? config) {
  if (config is! YamlMap) return;
  const pinOverrides = {'opencv_version', 'opencv_dir', 'skip_build'};
  for (final entry in config.entries) {
    if (pinOverrides.contains(entry.key)) {
      throw StateError(
        'Verify the OpenCV build override "${entry.key}" in $nativeReleasePath '
        'and the release SBOM verifier before enabling it.',
      );
    }
    if (entry.value is YamlMap) _checkOpenCvOverrides(entry.value);
  }
}

void _verifyWebRtcPins(Map<String, dynamic> webrtc) {
  final desktopVersion = _readWebRtcPin('binary_version');
  final urlBase = _readWebRtcPin(
    'download_url',
  ).replaceFirst(RegExp(r'/+$'), '');
  for (final target in const {
    'linux-x64': 'linux',
    'windows-x64': 'win',
  }.entries) {
    final release = webrtc[target.key] as Map<String, dynamic>;
    final url =
        '$urlBase/$desktopVersion/libwebrtc-${target.value}-x64-release.zip';
    if (release['version'] != desktopVersion || release['downloadUrl'] != url) {
      throw StateError(
        'Native WebRTC build pin changed for ${target.key}. '
        'Update and verify $nativeReleasePath.',
      );
    }
  }

  final podspec = File(
    '$_webRtcFork/macos/flutter_webrtc.podspec',
  ).readAsStringSync();
  final version = RegExp(
    "s\\.dependency\\s+['\"]WebRTC-SDK['\"],\\s*['\"]([0-9.]+)['\"]",
  ).firstMatch(podspec)?.group(1);
  if (version == null ||
      webrtc['macos']['version'] != version ||
      webrtc['macos']['downloadUrl'] !=
          'https://github.com/webrtc-sdk/Specs/releases/download/$version/WebRTC.xcframework.zip') {
    throw StateError(
      'macOS WebRTC-SDK build pin changed. '
      'Update and verify $nativeReleasePath.',
    );
  }
}

List<SbomComponent> _openCvComponents(Map<String, dynamic> opencv) {
  final version = opencv['version'] as String;
  final revision = opencv['revision'] as String;
  final entries = opencv['components'] as Map<String, dynamic>;
  final targets = opencv['targets'] as Map<String, dynamic>;
  final platforms = <String, List<String>>{
    for (final component in entries.keys) component: [],
  };
  for (final target in targets.entries) {
    for (final key in (target.value['components'] as List).cast<String>()) {
      final covered = platforms[key];
      if (covered == null || covered.contains(target.key)) {
        throw StateError(
          'Invalid native SBOM component "$key" on ${target.key}.',
        );
      }
      covered.add(target.key);
    }
  }
  final children = [
    for (final entry in entries.entries)
      _openCvDependency(
        entry.key,
        entry.value as Map<String, dynamic>,
        platforms[entry.key]!,
        revision,
      ),
  ];
  return [
    SbomComponent(
      ref: 'runtime:opencv@$version',
      group: 'native-runtime',
      type: 'library',
      name: 'OpenCV',
      version: version,
      purl: 'pkg:github/opencv/opencv@$version',
      vcsUrl: _openCvSource,
      downloadUrl: '$_openCvSource/archive/refs/tags/$version.tar.gz',
      resolvedRevision: revision,
      platforms: targets.keys.toList(),
      license: 'Apache-2.0',
      supplier: 'OpenCV',
      supplierUrl: _openCvSource,
      dependsOn: children.map((c) => c.ref).toList(),
      note:
          'Statically included in the desktop dartcv4 native library. '
          'The release gate checks its build report for each shipped target.',
    ),
    ...children,
  ];
}

SbomComponent _openCvDependency(
  String id,
  Map<String, dynamic> entry,
  List<String> platforms,
  String revision,
) {
  if (platforms.isEmpty) {
    throw StateError('Native SBOM component "$id" has no target.');
  }
  final version = entry['version'] as String;
  final supplier = supplierFromUrl(
    entry['supplierUrl'] as String? ?? _openCvSource,
  );
  return SbomComponent(
    ref: 'runtime:opencv/$id@$version',
    group: 'native-runtime',
    type: 'library',
    name: entry['name'] as String,
    version: version,
    purl: entry['purl'] as String,
    license: entry['license'] as String,
    vcsUrl: '$_openCvSource/tree/$revision/${entry['source']}',
    supplier: supplier?.name,
    supplierUrl: supplier?.url,
    platforms: platforms,
    note:
        'Selected by the OpenCV build. Source or build pin at OpenCV $revision.',
  );
}

List<SbomComponent> _webRtcComponents(Map<String, dynamic> webrtc) => [
  for (final entry in webrtc.entries)
    SbomComponent(
      ref: 'runtime:libwebrtc/${entry.key}@${entry.value['version']}',
      group: 'native-runtime',
      type: 'library',
      name: 'libwebrtc',
      version: entry.value['version'] as String,
      purl: entry.key == 'macos'
          ? 'pkg:cocoapods/WebRTC-SDK@${entry.value['version']}'
          : 'pkg:github/webrtc-sdk/libwebrtc-wrapper@${entry.value['version']}?${entry.key == 'linux-x64' ? 'arch=x86_64&os=linux' : 'arch=x86_64&os=windows'}',
      platforms: entry.key == 'macos'
          ? ['macos-x64', 'macos-arm64']
          : [entry.key],
      downloadUrl: entry.value['downloadUrl'] as String,
      vcsUrl: _webRtcSource,
      sha256: entry.value['archiveSha256'] as String,
      license: entry.key == 'macos' ? 'BSD-3-Clause' : 'BSD-3-Clause AND MIT',
      supplier: 'WebRTC SDK',
      supplierUrl: 'https://github.com/webrtc-sdk',
      note:
          'Upstream archive SHA-256. The release gate checks the packaged '
          'binary against the pinned upstream build. The upstream archive '
          'does not provide a dependency SBOM for its internal libraries.',
    ),
];

SbomComponent _xclipComponent(
  Map<String, dynamic> entry,
  Map<String, Directory> roots,
) {
  final root = roots['quill_native_bridge_linux']!;
  final package =
      loadYaml(
            File.fromUri(root.uri.resolve('pubspec.yaml')).readAsStringSync(),
          )
          as YamlMap;
  final binary = File.fromUri(root.uri.resolve('assets/xclip'));
  final digest = sha256.convert(binary.readAsBytesSync()).toString();
  if (package['version'] != entry['packageVersion'] ||
      digest != entry['binarySha256']) {
    throw StateError(
      'Linux xclip binary changed. Update and verify $nativeReleasePath.',
    );
  }
  final version = entry['version'] as String;
  const source = 'https://github.com/astrand/xclip';
  final supplier = supplierFromUrl(package['repository'] as String?);
  return SbomComponent(
    ref: 'runtime:xclip@$version',
    group: 'native-runtime',
    type: 'application',
    name: 'xclip',
    version: version,
    purl: 'pkg:github/astrand/xclip@$version',
    sha256: digest,
    vcsUrl: '$source/tree/$version',
    supplier: supplier?.name,
    supplierUrl: supplier?.url,
    license: 'GPL-2.0-or-later',
    platforms: const ['linux-x64'],
    note:
        'SHA-256 of the standalone binary shipped as a Linux asset of '
        'quill_native_bridge_linux. The version comes from the binary banner.',
  );
}
