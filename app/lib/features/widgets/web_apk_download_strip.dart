import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/app_tokens.dart';

class WebApkDownloadStrip extends StatefulWidget {
  const WebApkDownloadStrip({super.key});

  @override
  State<WebApkDownloadStrip> createState() => _WebApkDownloadStripState();
}

class _WebApkDownloadStripState extends State<WebApkDownloadStrip> {
  late Future<_PublishedAndroidApk> _apkFuture;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _reloadApkInfo();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }
      _reloadApkInfo();
    });
  }

  void _reloadApkInfo() {
    setState(() {
      _apkFuture = _loadApkInfo();
    });
  }

  Future<_PublishedAndroidApk> _loadApkInfo() async {
    if (!kIsWeb) {
      return const _PublishedAndroidApk.unavailable();
    }

    final cacheBust = DateTime.now().millisecondsSinceEpoch;
    final candidates = _metadataCandidates(cacheBust);

    for (final candidate in candidates) {
      try {
        final response = await http.get(Uri.parse(candidate));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          continue;
        }
        final raw = response.body;
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        return _PublishedAndroidApk.fromJson(decoded);
      } catch (_) {
        continue;
      }
    }

    return const _PublishedAndroidApk.unavailable(
      statusMessage:
          'APK metadata не найдены. Проверь публикацию /downloads/android-apk.json на текущем домене.',
    );
  }

  List<String> _metadataCandidates(int cacheBust) {
    final envUrl = const String.fromEnvironment('APK_METADATA_URL').trim();
    final rootRelative =
        Uri.base.resolve('/downloads/android-apk.json?v=$cacheBust').toString();
    final localRelative =
        Uri.base.resolve('downloads/android-apk.json?v=$cacheBust').toString();

    return <String>{
      if (envUrl.isNotEmpty) _appendCacheBust(envUrl, cacheBust),
      rootRelative,
      localRelative,
    }.toList(growable: false);
  }

  String _appendCacheBust(String rawUrl, int cacheBust) {
    final uri = Uri.parse(rawUrl);
    final query = Map<String, String>.from(uri.queryParameters)
      ..['v'] = '$cacheBust';
    return uri.replace(queryParameters: query).toString();
  }

  Uri _resolveDownloadUri(String downloadPath) {
    final path = downloadPath.trim();
    if (path.isEmpty) {
      return Uri.base.resolve('/downloads/');
    }

    final parsed = Uri.tryParse(path);
    if (parsed != null && parsed.hasScheme) {
      return parsed;
    }

    if (path.startsWith('/')) {
      return Uri.base.resolve(path);
    }

    return Uri.base.resolve('/${path.replaceFirst(RegExp(r'^/+'), '')}');
  }

  Future<void> _openDownload(_PublishedAndroidApk apk) async {
    final uri = _resolveDownloadUri(apk.downloadPath);
    await launchUrl(uri, webOnlyWindowName: '_self');
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    if (!kIsWeb) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<_PublishedAndroidApk>(
      future: _apkFuture,
      builder: (context, snapshot) {
        final apk = snapshot.data ?? const _PublishedAndroidApk.unavailable();
        final isReady = apk.available;

        return Container(
          margin: const EdgeInsets.only(top: AppTokens.space8),
          padding: const EdgeInsets.all(AppTokens.space12),
          decoration: BoxDecoration(
            color: colors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            border: Border.all(color: colors.line),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact =
                  constraints.maxWidth <= AppTokens.breakpointCompact;

              final content = <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'ANDROID APK',
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        isReady
                            ? 'Скачать Android APK'
                            : 'Android APK пока недоступен',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppTokens.space4),
                      Text(
                        isReady
                            ? 'Сборка: ${apk.builtAtLabel}\nФайл: ${apk.fileName}'
                            : apk.statusMessage.isNotEmpty
                                ? apk.statusMessage
                                : 'Опубликуй APK через publish-скрипт, и сайт сразу покажет свежую кнопку.',
                        style: TextStyle(
                          color: colors.textSoft,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTokens.space12),
                SizedBox(
                  width: isCompact ? double.infinity : 208,
                  child: FilledButton(
                    onPressed: isReady ? () => _openDownload(apk) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.text,
                      foregroundColor: colors.surfaceStrong,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text('Скачать APK'),
                  ),
                ),
              ];

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    content.first,
                    const SizedBox(height: AppTokens.space12),
                    content.last,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: content,
              );
            },
          ),
        );
      },
    );
  }
}

class _PublishedAndroidApk {
  const _PublishedAndroidApk({
    required this.available,
    required this.fileName,
    required this.downloadPath,
    required this.builtAtLabel,
    this.statusMessage = '',
  });

  const _PublishedAndroidApk.unavailable({
    this.statusMessage = '',
  })  : available = false,
        fileName = '',
        downloadPath = '',
        builtAtLabel = 'неизвестно';

  final bool available;
  final String fileName;
  final String downloadPath;
  final String builtAtLabel;
  final String statusMessage;

  factory _PublishedAndroidApk.fromJson(Map<String, dynamic> json) {
    return _PublishedAndroidApk(
      available: json['available'] == true,
      fileName: json['fileName'] as String? ?? '',
      downloadPath: json['downloadPath'] as String? ?? '',
      builtAtLabel: json['builtAtLabel'] as String? ?? 'неизвестно',
      statusMessage: json['statusMessage'] as String? ?? '',
    );
  }
}
