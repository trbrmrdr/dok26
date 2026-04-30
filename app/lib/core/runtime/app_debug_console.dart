import 'package:flutter/material.dart';
import 'package:logarte/logarte.dart';

class AppDebugConsole {
  AppDebugConsole._();

  static bool _isConsoleOpen = false;

  static final Logarte instance = Logarte(
    ignorePassword: true,
    logBufferLength: 2500,
    disableDebugConsoleLogs: true,
    customTab: const _AppLayerLogsTab(),
  );

  static Future<void> open(BuildContext context) async {
    if (_isConsoleOpen) {
      return;
    }

    _isConsoleOpen = true;
    instance.detachOverlay();
    try {
      await instance.openConsole(context);
    } finally {
      instance.detachOverlay();
      _isConsoleOpen = false;
    }
  }

  static void action(String message, {String scope = 'ui'}) {
    log(scope, message);
  }

  static void gps(String message, {Object? error, StackTrace? stackTrace}) {
    log('gps', message, error: error, stackTrace: stackTrace);
  }

  static void health(String message, {Object? error, StackTrace? stackTrace}) {
    log('health', message, error: error, stackTrace: stackTrace);
  }

  static void log(
    String scope,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    final buffer = StringBuffer('[$scope] $message');
    if (error != null) {
      buffer.write('\nerror: $error');
    }

    instance.log(
      buffer.toString(),
      source: _source(scope, error: error, message: message),
      stackTrace: stackTrace,
    );
  }

  static void network({
    required String method,
    required Uri uri,
    required Map<String, String> requestHeaders,
    Object? requestBody,
    int? statusCode,
    Map<String, String>? responseHeaders,
    Object? responseBody,
    DateTime? sentAt,
    DateTime? receivedAt,
    Object? error,
  }) {
    final normalizedMethod = method.toUpperCase();
    instance.network(
      request: NetworkRequestLogarteEntry(
        url: _redactedUri(uri),
        method: normalizedMethod,
        headers: _redactHeaders(requestHeaders),
        body: _summarizePayload(requestBody),
        sentAt: sentAt,
      ),
      response: NetworkResponseLogarteEntry(
        statusCode: statusCode,
        headers:
            responseHeaders == null ? null : _redactHeaders(responseHeaders),
        body: error == null
            ? _summarizePayload(responseBody)
            : <String, Object?>{
                'error': error.toString(),
                if (responseBody != null)
                  'body': _summarizePayload(responseBody),
              },
        receivedAt: receivedAt,
      ),
      write: false,
    );
  }

  static String _source(
    String scope, {
    required Object? error,
    required String message,
  }) {
    if (error != null) {
      return 'error/$scope';
    }

    final lower = message.toLowerCase();
    if (lower.contains('failed') ||
        lower.contains('error') ||
        lower.contains('unavailable')) {
      return 'warn/$scope';
    }

    return 'info/$scope';
  }

  static String _redactedUri(Uri uri) {
    if (!uri.hasQuery) {
      return uri.toString();
    }

    final safeQuery = <String, String>{};
    uri.queryParameters.forEach((key, value) {
      safeQuery[key] = _isSensitiveKey(key) ? '<redacted>' : value;
    });

    return uri.replace(queryParameters: safeQuery).toString();
  }

  static Map<String, String> _redactHeaders(Map<String, String> headers) {
    return headers.map(
      (key, value) => MapEntry(
        key,
        _isSensitiveKey(key) ? '<redacted>' : value,
      ),
    );
  }

  static Object? _summarizePayload(Object? value, {int depth = 0}) {
    if (value == null || value is num || value is bool || value is DateTime) {
      return value;
    }

    if (value is String) {
      return value.length <= 800 ? value : '${value.substring(0, 800)}...';
    }

    if (value is Map) {
      if (depth >= 3) {
        return 'Map(keys: ${value.length})';
      }

      final result = <String, Object?>{};
      var added = 0;
      for (final entry in value.entries) {
        if (added >= 24) {
          result['...'] = '${value.length - added} more keys';
          break;
        }
        final key = entry.key.toString();
        result[key] = _isSensitiveKey(key)
            ? '<redacted>'
            : _summarizePayload(entry.value, depth: depth + 1);
        added += 1;
      }
      return result;
    }

    if (value is Iterable) {
      final count = value.length;
      if (depth >= 2 || count > 8) {
        return 'List(length: $count)';
      }
      return value
          .map((item) => _summarizePayload(item, depth: depth + 1))
          .toList(growable: false);
    }

    final text = value.toString();
    return text.length <= 800 ? text : '${text.substring(0, 800)}...';
  }

  static bool _isSensitiveKey(String key) {
    final lower = key.toLowerCase();
    return lower == 'authorization' ||
        lower == 'x-watch-guard-key' ||
        lower == 'x-ingest-key' ||
        lower.contains('token') ||
        lower.contains('password') ||
        lower.contains('secret') ||
        lower.contains('api_key') ||
        lower.contains('api-key') ||
        lower == 'apikey' ||
        lower == 'devicekey' ||
        lower == 'device_key' ||
        lower == 'stabledevicekey' ||
        lower == 'stable_device_key' ||
        lower == 'serverstabledevicekey';
  }
}

class _AppLayerLogsTab extends StatelessWidget {
  const _AppLayerLogsTab();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xFF0E1116)),
        child: Column(
          children: <Widget>[
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFF252B36)),
                ),
              ),
              child: const TabBar(
                labelColor: Color(0xFFE6EDF3),
                unselectedLabelColor: Color(0xFF7D8590),
                indicatorColor: Color(0xFF58A6FF),
                tabs: <Widget>[
                  Tab(text: 'GPS'),
                  Tab(text: 'Device layer'),
                ],
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: <Widget>[
                  _LayerLogList(kind: _AppLayerLogKind.gps),
                  _LayerLogList(kind: _AppLayerLogKind.health),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _AppLayerLogKind { gps, health }

class _LayerLogList extends StatelessWidget {
  const _LayerLogList({required this.kind});

  final _AppLayerLogKind kind;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<LogarteEntry>>(
      valueListenable: AppDebugConsole.instance.logs,
      builder: (context, logs, _) {
        final items = logs.where(_matches).toList(growable: false);
        if (items.isEmpty) {
          return Center(
            child: Text(
              kind == _AppLayerLogKind.gps
                  ? 'GPS событий пока нет'
                  : 'Device layer событий пока нет',
              style: const TextStyle(
                color: Color(0xFF7D8590),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: items.length,
          separatorBuilder: (_, __) => const Divider(
            height: 1,
            color: Color(0xFF252B36),
          ),
          itemBuilder: (context, index) => _LayerLogTile(entry: items[index]),
        );
      },
    );
  }

  bool _matches(LogarteEntry entry) {
    if (entry is NetworkLogarteEntry) {
      return false;
    }
    final text = _entrySearchText(entry);
    return switch (kind) {
      _AppLayerLogKind.gps => text.contains('/gps') ||
          text.contains('[gps]') ||
          text.contains('gps '),
      _AppLayerLogKind.health => text.contains('/health') ||
          text.contains('/watch') ||
          text.contains('[health]') ||
          text.contains('[watch]') ||
          text.contains('device layer') ||
          text.contains('health connect') ||
          text.contains('health layer') ||
          text.contains('vendor sdk') ||
          text.contains('vendor_sdk') ||
          text.contains('ble') ||
          text.contains('gatt') ||
          text.contains('pair') ||
          text.contains('scan') ||
          text.contains('collector') ||
          text.contains('android_health_layer') ||
          text.contains('android_ble_metrics') ||
          text.contains('zepp_app_sdk'),
    };
  }

  String _entrySearchText(LogarteEntry entry) {
    if (entry is PlainLogarteEntry) {
      return '${entry.source ?? ''} ${entry.message}'.toLowerCase();
    }
    if (entry is NetworkLogarteEntry) {
      return '${entry.request.url} ${entry.request.body} ${entry.response.body}'
          .toLowerCase();
    }
    if (entry is DatabaseLogarteEntry) {
      return '${entry.source} ${entry.target} ${entry.value}'.toLowerCase();
    }
    return entry.contents.join(' ').toLowerCase();
  }
}

class _LayerLogTile extends StatelessWidget {
  const _LayerLogTile({required this.entry});

  final LogarteEntry entry;

  @override
  Widget build(BuildContext context) {
    final severity = _severity(entry);
    final subtitle = _subtitle(entry);
    final color = switch (severity) {
      _LayerLogSeverity.error => const Color(0xFFFF7B72),
      _LayerLogSeverity.warn => const Color(0xFFF2CC60),
      _LayerLogSeverity.ok => const Color(0xFF7EE787),
      _LayerLogSeverity.info => const Color(0xFF58A6FF),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 5),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _title(entry),
                  style: const TextStyle(
                    color: Color(0xFFE6EDF3),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${entry.timeFormatted} · ${_source(entry)}',
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF9BA3AF),
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _title(LogarteEntry entry) {
    if (entry is NetworkLogarteEntry) {
      return '${entry.request.method} ${Uri.tryParse(entry.request.url)?.path ?? entry.request.url}';
    }
    if (entry is PlainLogarteEntry) {
      return entry.message.split('\n').first;
    }
    if (entry is DatabaseLogarteEntry) {
      return '${entry.source}: ${entry.target}';
    }
    return entry.contents.isEmpty ? 'event' : entry.contents.first;
  }

  String _subtitle(LogarteEntry entry) {
    if (entry is NetworkLogarteEntry) {
      return 'status=${entry.response.statusCode ?? 'none'} response=${entry.response.body}';
    }
    if (entry is PlainLogarteEntry) {
      final lines = entry.message.split('\n');
      return lines.length <= 1 ? '' : lines.skip(1).join('\n');
    }
    if (entry is DatabaseLogarteEntry) {
      return entry.value?.toString() ?? '';
    }
    return entry.contents.skip(1).join('\n');
  }

  String _source(LogarteEntry entry) {
    if (entry is PlainLogarteEntry) {
      return entry.source ?? 'log';
    }
    if (entry is NetworkLogarteEntry) {
      return 'network';
    }
    if (entry is DatabaseLogarteEntry) {
      return entry.source;
    }
    return entry.type.name;
  }

  _LayerLogSeverity _severity(LogarteEntry entry) {
    final text =
        '${_title(entry)} ${_subtitle(entry)} ${_source(entry)}'.toLowerCase();
    if (entry is NetworkLogarteEntry) {
      final statusCode = entry.response.statusCode;
      if (statusCode == null || statusCode >= 400) {
        return _LayerLogSeverity.error;
      }
      return _LayerLogSeverity.ok;
    }
    if (text.contains('error') ||
        text.contains('failed') ||
        text.contains('denied') ||
        text.contains('disabled') ||
        text.contains('unavailable')) {
      return _LayerLogSeverity.error;
    }
    if (text.contains('skipped') ||
        text.contains('partial') ||
        text.contains('rate_limited') ||
        text.contains('poor')) {
      return _LayerLogSeverity.warn;
    }
    if (text.contains('saved') ||
        text.contains('persisted') ||
        text.contains('ok') ||
        text.contains('connected')) {
      return _LayerLogSeverity.ok;
    }
    return _LayerLogSeverity.info;
  }
}

enum _LayerLogSeverity { info, ok, warn, error }
