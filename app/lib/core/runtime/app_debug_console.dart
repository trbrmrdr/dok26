import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:logarte/logarte.dart';

import '../models/local_records.dart';
import '../state/app_controller.dart';
import '../state/app_scope.dart';
import 'runtime_log_store.dart';

class AppDebugConsole {
  AppDebugConsole._();

  static bool _isConsoleOpen = false;

  static final Logarte instance = Logarte(
    ignorePassword: true,
    logBufferLength: 2500,
    disableDebugConsoleLogs: true,
  );

  static Future<void> open(BuildContext context) async {
    if (_isConsoleOpen) {
      return;
    }

    _isConsoleOpen = true;
    instance.detachOverlay();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => const _AppDebugConsoleScreen(),
          settings: const RouteSettings(name: '/app_logs'),
        ),
      );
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
    String? level,
    Iterable<String> tags = const <String>[],
    Map<String, Object?> context = const <String, Object?>{},
    Object? error,
    StackTrace? stackTrace,
    bool persist = true,
  }) {
    final buffer = StringBuffer('[$scope] $message');
    if (error != null) {
      buffer.write('\nerror: $error');
    }

    if (persist) {
      unawaited(
        RuntimeLogStore.appendEvent(
          scope: scope,
          level: level,
          message: message,
          tags: tags,
          context: context,
          error: error,
          stackTrace: stackTrace,
        ),
      );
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
    bool persist = true,
  }) {
    final normalizedMethod = method.toUpperCase();
    final safeUrl = _redactedUri(uri);
    final summarizedRequestBody = _summarizePayload(requestBody);
    final summarizedResponseBody = error == null
        ? _summarizePayload(responseBody)
        : <String, Object?>{
            'error': error.toString(),
            if (responseBody != null) 'body': _summarizePayload(responseBody),
          };
    if (persist) {
      unawaited(
        RuntimeLogStore.appendEvent(
          scope: 'network',
          level: _networkLevel(statusCode: statusCode, error: error),
          message: _networkMessage(
            method: normalizedMethod,
            uri: uri,
            statusCode: statusCode,
            error: error,
          ),
          tags: <String>[
            'network',
            normalizedMethod.toLowerCase(),
            if (statusCode != null) 'http_${statusCode ~/ 100}xx',
          ],
          context: <String, Object?>{
            'operation': 'http_request',
            'method': normalizedMethod,
            'url': safeUrl,
            'path': uri.path,
            if (statusCode != null) 'statusCode': statusCode,
            if (sentAt != null) 'sentAtIso': sentAt.toUtc().toIso8601String(),
            if (receivedAt != null)
              'receivedAtIso': receivedAt.toUtc().toIso8601String(),
            if (sentAt != null && receivedAt != null)
              'durationMs': receivedAt.difference(sentAt).inMilliseconds,
            'requestHeaders': _redactHeaders(requestHeaders),
            if (requestBody != null) 'requestBody': summarizedRequestBody,
            if (responseHeaders != null)
              'responseHeaders': _redactHeaders(responseHeaders),
            if (responseBody != null || error != null)
              'responseBody': summarizedResponseBody,
          },
          error: error,
          recordedAtUtc: sentAt?.toUtc(),
        ),
      );
    }
    instance.network(
      request: NetworkRequestLogarteEntry(
        url: safeUrl,
        method: normalizedMethod,
        headers: _redactHeaders(requestHeaders),
        body: summarizedRequestBody,
        sentAt: sentAt,
      ),
      response: NetworkResponseLogarteEntry(
        statusCode: statusCode,
        headers:
            responseHeaders == null ? null : _redactHeaders(responseHeaders),
        body: summarizedResponseBody,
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

  static String _networkLevel({
    required int? statusCode,
    required Object? error,
  }) {
    if (error != null || (statusCode != null && statusCode >= 500)) {
      return 'error';
    }
    if (statusCode != null && statusCode >= 400) {
      return 'warn';
    }
    return 'info';
  }

  static String _networkMessage({
    required String method,
    required Uri uri,
    required int? statusCode,
    required Object? error,
  }) {
    final status = statusCode == null ? 'pending' : statusCode.toString();
    final suffix = error == null ? status : 'failed: $error';
    return '$method ${uri.path} $suffix';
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
      final safe = RuntimeLogSanitizer.sanitizeValue(value).toString();
      return safe.length <= 800 ? safe : '${safe.substring(0, 800)}...';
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
    final safe = RuntimeLogSanitizer.sanitizeValue(text).toString();
    return safe.length <= 800 ? safe : '${safe.substring(0, 800)}...';
  }

  static bool _isSensitiveKey(String key) {
    return RuntimeLogSanitizer.isSensitiveKey(key);
  }
}

class _AppDebugConsoleScreen extends StatelessWidget {
  const _AppDebugConsoleScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1116),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E1116),
        foregroundColor: const Color(0xFFE6EDF3),
        title: const Text('Логи'),
      ),
      body: const _PersistedDiagnosticsTab(),
    );
  }
}

class _PersistedDiagnosticsTab extends StatefulWidget {
  const _PersistedDiagnosticsTab();

  @override
  State<_PersistedDiagnosticsTab> createState() =>
      _PersistedDiagnosticsTabState();
}

class _PersistedDiagnosticsTabState extends State<_PersistedDiagnosticsTab>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  Future<_DiagnosticsSnapshot>? _snapshotFuture;
  AppController? _controller;
  Timer? _ticker;
  String _revision = '';
  String _uploadFilter = 'all';
  String _levelFilter = 'all';
  String _scopeFilter = 'all';
  String _sourceFilter = 'all';
  String _tagFilter = 'all';
  bool _busy = false;
  int _tick = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        return;
      }
      final controller = _controller;
      setState(() {
        _tick += 1;
        if (controller != null && _tick % 5 == 0) {
          _snapshotFuture = _loadSnapshot(controller);
        }
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppScope.of(context);
    _controller = controller;
    final revision = _diagnosticsRevision(controller);
    if (_snapshotFuture == null || revision != _revision) {
      _revision = revision;
      _snapshotFuture = _loadSnapshot(controller);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<_DiagnosticsSnapshot> _loadSnapshot(AppController controller) async {
    final runtimeLogs = await RuntimeLogStore.loadRecent(limit: 500);
    final runtimeLogUploadStats = await RuntimeLogStore.loadUploadStats();
    return _DiagnosticsSnapshot.fromRecords(
      runtimeLogs: runtimeLogs,
      runtimeLogUploadStats: runtimeLogUploadStats,
      deviceStates: controller.recentDeviceStateRecords,
      locations: controller.recentLocationRecords,
      vitals: controller.recentVitalRecords,
      metrics: controller.recentMetricRecords,
    );
  }

  String _diagnosticsRevision(AppController controller) {
    final latestDeviceState = controller.recentDeviceStateRecords.isEmpty
        ? ''
        : '${controller.recentDeviceStateRecords.first.id}:${controller.recentDeviceStateRecords.first.uploadState}';
    final latestLocation = controller.recentLocationRecords.isEmpty
        ? ''
        : '${controller.recentLocationRecords.first.id}:${controller.recentLocationRecords.first.uploadState}';
    final latestVital = controller.recentVitalRecords.isEmpty
        ? ''
        : '${controller.recentVitalRecords.first.id}:${controller.recentVitalRecords.first.uploadState}';
    final latestMetric = controller.recentMetricRecords.isEmpty
        ? ''
        : '${controller.recentMetricRecords.first.id}:${controller.recentMetricRecords.first.uploadState}';
    return <String>[
      controller.serverSyncState.lastUploadAtIso,
      controller.serverSyncState.lastSuccessfulUploadAtIso,
      controller.serverSyncState.lastUploadStatus,
      latestDeviceState,
      latestLocation,
      latestVital,
      latestMetric,
    ].join('|');
  }

  void _reload(AppController controller) {
    setState(() {
      _revision = _diagnosticsRevision(controller);
      _snapshotFuture = _loadSnapshot(controller);
    });
  }

  Future<void> _uploadNow(AppController controller) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await controller.refreshServerSyncNow();
      _reload(controller);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmClear(AppController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        title: const Text(
          'Удалить runtime logs?',
          style: TextStyle(color: Color(0xFFE6EDF3)),
        ),
        content: const Text(
          'Будут очищены только persisted runtime logs. Device-state записи останутся в локальных данных.',
          style: TextStyle(color: Color(0xFF9BA3AF), height: 1.35),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF7B72),
              foregroundColor: const Color(0xFF0E1116),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await RuntimeLogStore.clear();
    AppDebugConsole.log(
      'logs',
      'Runtime logs cleared from diagnostics console.',
      persist: false,
    );
    _reload(controller);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = AppScope.of(context);
    return FutureBuilder<_DiagnosticsSnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        final data = snapshot.data ?? _DiagnosticsSnapshot.empty();
        final rows = _filteredRows(data.rows);
        return Column(
          children: <Widget>[
            _DiagnosticsHeader(
              controller: controller,
              data: data,
              busy: _busy,
              onUploadNow: () => _uploadNow(controller),
              onClear: () => _confirmClear(controller),
            ),
            _DiagnosticsFilters(
              rows: data.rows,
              uploadFilter: _uploadFilter,
              levelFilter: _levelFilter,
              scopeFilter: _scopeFilter,
              sourceFilter: _sourceFilter,
              tagFilter: _tagFilter,
              searchController: _searchController,
              onUploadFilterChanged: (value) => setState(
                () => _uploadFilter = value ?? 'all',
              ),
              onLevelFilterChanged: (value) => setState(
                () => _levelFilter = value ?? 'all',
              ),
              onScopeFilterChanged: (value) => setState(
                () => _scopeFilter = value ?? 'all',
              ),
              onSourceFilterChanged: (value) => setState(
                () => _sourceFilter = value ?? 'all',
              ),
              onTagFilterChanged: (value) => setState(
                () => _tagFilter = value ?? 'all',
              ),
            ),
            Expanded(
              child: snapshot.connectionState == ConnectionState.waiting &&
                      snapshot.data == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF58A6FF),
                      ),
                    )
                  : rows.isEmpty
                      ? const Center(
                          child: Text(
                            'Подходящих логов пока нет',
                            style: TextStyle(
                              color: Color(0xFF7D8590),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 18),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            color: Color(0xFF252B36),
                          ),
                          itemBuilder: (context, index) => _DiagnosticsTile(
                            row: rows[index],
                            nextUploadLabel: _nextUploadLabel(controller),
                          ),
                        ),
            ),
          ],
        );
      },
    );
  }

  List<_DiagnosticsRow> _filteredRows(List<_DiagnosticsRow> rows) {
    final query = _searchController.text.trim().toLowerCase();
    return rows.where((row) {
      if (_sourceFilter != 'all' && row.sourceKind != _sourceFilter) {
        return false;
      }
      if (_levelFilter != 'all' && row.level != _levelFilter) {
        return false;
      }
      if (_scopeFilter != 'all' && row.scope != _scopeFilter) {
        return false;
      }
      if (_tagFilter != 'all' && !row.tags.contains(_tagFilter)) {
        return false;
      }
      if (!_matchesUploadFilter(row)) {
        return false;
      }
      if (query.isNotEmpty && !row.searchText.contains(query)) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  bool _matchesUploadFilter(_DiagnosticsRow row) {
    return switch (_uploadFilter) {
      'sent' => row.uploadState == 'uploaded',
      'pending' => row.uploadState != 'uploaded' && !row.isFailed,
      'failed' => row.isFailed,
      _ => true,
    };
  }
}

class _DiagnosticsHeader extends StatelessWidget {
  const _DiagnosticsHeader({
    required this.controller,
    required this.data,
    required this.busy,
    required this.onUploadNow,
    required this.onClear,
  });

  final AppController controller;
  final _DiagnosticsSnapshot data;
  final bool busy;
  final VoidCallback onUploadNow;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final sync = controller.serverSyncState;
    final lastSuccessful = sync.lastSuccessfulUploadAtIso.trim().isNotEmpty
        ? sync.lastSuccessfulUploadAtIso
        : sync.lastUploadAtIso;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0E1116),
        border: Border(bottom: BorderSide(color: Color(0xFF252B36))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _InfoPill(
                label: 'Последняя выгрузка',
                value: _formatIsoLabel(lastSuccessful),
              ),
              _InfoPill(
                label: 'Следующая',
                value: _nextUploadLabel(controller),
              ),
              _InfoPill(
                label: 'Статус',
                value: sync.lastUploadStatus.trim().isEmpty
                    ? 'нет запуска'
                    : sync.lastUploadStatus,
              ),
              _InfoPill(
                label: 'Логи',
                value:
                    '${data.runtimeLogUploadStats.sentCount} отправлено · ${data.runtimeLogUploadStats.pendingCount} ждёт · ${data.runtimeLogUploadStats.failedCount} ошибка · ${data.runtimeLogUploadStats.totalCount} всего',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton(
                onPressed: busy ? null : onUploadNow,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF58A6FF),
                  foregroundColor: const Color(0xFF0E1116),
                  minimumSize: const Size(0, 38),
                ),
                child: Text(busy ? 'Выгружаю...' : 'Выгрузить'),
              ),
              OutlinedButton(
                onPressed: busy ? null : onClear,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF7B72),
                  side: const BorderSide(color: Color(0xFFFF7B72)),
                  minimumSize: const Size(0, 38),
                ),
                child: const Text('Удалить'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiagnosticsFilters extends StatelessWidget {
  const _DiagnosticsFilters({
    required this.rows,
    required this.uploadFilter,
    required this.levelFilter,
    required this.scopeFilter,
    required this.sourceFilter,
    required this.tagFilter,
    required this.searchController,
    required this.onUploadFilterChanged,
    required this.onLevelFilterChanged,
    required this.onScopeFilterChanged,
    required this.onSourceFilterChanged,
    required this.onTagFilterChanged,
  });

  final List<_DiagnosticsRow> rows;
  final String uploadFilter;
  final String levelFilter;
  final String scopeFilter;
  final String sourceFilter;
  final String tagFilter;
  final TextEditingController searchController;
  final ValueChanged<String?> onUploadFilterChanged;
  final ValueChanged<String?> onLevelFilterChanged;
  final ValueChanged<String?> onScopeFilterChanged;
  final ValueChanged<String?> onSourceFilterChanged;
  final ValueChanged<String?> onTagFilterChanged;

  @override
  Widget build(BuildContext context) {
    final levels = _sortedValues(rows.map((row) => row.level));
    final scopes = _sortedValues(rows.map((row) => row.scope));
    final sources = _sortedValues(rows.map((row) => row.sourceKind));
    final tags = _sortedValues(rows.expand((row) => row.tags));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: Color(0xFF111722),
        border: Border(bottom: BorderSide(color: Color(0xFF252B36))),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          _DarkDropdown(
            label: 'Статус',
            value: uploadFilter,
            values: const <String>['all', 'sent', 'pending', 'failed'],
            display: const <String, String>{
              'all': 'все',
              'sent': 'отправлено',
              'pending': 'не отправлено',
              'failed': 'ошибка',
            },
            onChanged: onUploadFilterChanged,
          ),
          _DarkDropdown(
            label: 'Тип',
            value: sourceFilter,
            values: <String>['all', ...sources],
            display: const <String, String>{
              'all': 'все',
              'runtime': 'Runtime',
              'device': 'Device',
              'gps': 'GPS',
              'health': 'Health',
              'network': 'Network',
              'upload': 'Upload',
              'permission': 'Permission',
              'server': 'Server',
              'watch': 'Watch',
              'layer': 'Layer',
              'update': 'Update',
              'navigation': 'Navigation',
              'database': 'Database',
            },
            onChanged: onSourceFilterChanged,
          ),
          _DarkDropdown(
            label: 'Тег',
            value: tagFilter,
            values: <String>['all', ...tags],
            display: const <String, String>{
              'all': 'все',
              'gps': 'GPS',
              'health': 'Health',
              'layer': 'Layer',
              'permission': 'Permission',
              'upload': 'Upload',
              'server': 'Server',
              'network': 'Network',
              'watch': 'Watch',
              'update': 'Update',
              'runtime': 'Runtime',
              'device': 'Device',
              'database': 'Database',
              'navigation': 'Navigation',
            },
            onChanged: onTagFilterChanged,
          ),
          _DarkDropdown(
            label: 'Level',
            value: levelFilter,
            values: <String>['all', ...levels],
            display: const <String, String>{'all': 'все'},
            onChanged: onLevelFilterChanged,
          ),
          _DarkDropdown(
            label: 'Scope',
            value: scopeFilter,
            values: <String>['all', ...scopes],
            display: const <String, String>{'all': 'все'},
            onChanged: onScopeFilterChanged,
          ),
          SizedBox(
            width: 240,
            height: 44,
            child: TextField(
              controller: searchController,
              style: const TextStyle(color: Color(0xFFE6EDF3), fontSize: 12),
              decoration: InputDecoration(
                labelText: 'Поиск',
                labelStyle: const TextStyle(color: Color(0xFF7D8590)),
                filled: true,
                fillColor: const Color(0xFF0E1116),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF30363D)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF58A6FF)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _sortedValues(Iterable<String> rawValues) {
    final values = rawValues
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: true);
    values.sort();
    return values;
  }
}

class _DarkDropdown extends StatelessWidget {
  const _DarkDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> values;
  final Map<String, String> display;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final effectiveValue = values.contains(value) ? value : 'all';
    return SizedBox(
      width: 150,
      height: 44,
      child: DropdownButtonFormField<String>(
        value: effectiveValue,
        isExpanded: true,
        dropdownColor: const Color(0xFF161B22),
        style: const TextStyle(color: Color(0xFFE6EDF3), fontSize: 12),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF7D8590), fontSize: 11),
          filled: true,
          fillColor: const Color(0xFF0E1116),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF30363D)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF58A6FF)),
          ),
        ),
        items: values
            .map(
              (item) => DropdownMenuItem<String>(
                value: item,
                child: Text(
                  display[item] ?? item,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(growable: false),
        onChanged: onChanged,
      ),
    );
  }
}

class _DiagnosticsTile extends StatelessWidget {
  const _DiagnosticsTile({
    required this.row,
    required this.nextUploadLabel,
  });

  final _DiagnosticsRow row;
  final String nextUploadLabel;

  @override
  Widget build(BuildContext context) {
    final color = _levelColor(row.level, row.uploadState);
    final uploadLabel = _uploadStateLabel(row.uploadState);
    final uploadDetail = row.uploadState == 'uploaded'
        ? row.uploadedAtIso.trim().isEmpty
            ? 'отправлено'
            : 'отправлено ${_formatIsoLabel(row.uploadedAtIso)}'
        : 'будет отправлено: $nextUploadLabel';
    final tagsLabel = row.tags.isEmpty
        ? ''
        : '\n${row.tags.take(6).map((tag) => '#$tag').join(' ')}';
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
        expansionTileTheme: const ExpansionTileThemeData(
          iconColor: Color(0xFF7D8590),
          collapsedIconColor: Color(0xFF7D8590),
        ),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
        leading: Container(
          width: 9,
          height: 9,
          margin: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        title: Text(
          row.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFFE6EDF3),
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${_formatIsoLabel(row.recordedAtIso)} · ${row.sourceLabel} · ${row.scope}\n$uploadLabel · $uploadDetail${row.uploadAttemptCount > 0 ? ' · попыток ${row.uploadAttemptCount}' : ''}$tagsLabel',
            style: TextStyle(
              color: row.isFailed ? const Color(0xFFFF7B72) : color,
              fontSize: 11,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        children: <Widget>[
          _DetailLine(label: 'id', value: row.id),
          _DetailLine(label: 'level', value: row.level),
          _DetailLine(label: 'upload_state', value: row.uploadState),
          if (row.tags.isNotEmpty)
            _DetailLine(label: 'tags', value: row.tags.join(', ')),
          if (row.context.isNotEmpty)
            _JsonDetailBlock(label: 'context', value: row.context),
          if (row.error != null && row.error!.trim().isNotEmpty)
            _DetailLine(label: 'error', value: row.error!),
          if (row.stackTrace != null && row.stackTrace!.trim().isNotEmpty)
            _DetailLine(label: 'stackTrace', value: row.stackTrace!),
        ],
      ),
    );
  }

  Color _levelColor(String level, String uploadState) {
    if (uploadState.contains('failed')) {
      return const Color(0xFFFF7B72);
    }
    return switch (level) {
      'fatal' || 'error' => const Color(0xFFFF7B72),
      'warn' => const Color(0xFFF2CC60),
      'debug' => const Color(0xFF7D8590),
      _ => const Color(0xFF58A6FF),
    };
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SelectableText(
        '$label: $value',
        style: const TextStyle(
          color: Color(0xFF9BA3AF),
          fontFamily: 'monospace',
          fontSize: 11,
          height: 1.35,
        ),
      ),
    );
  }
}

class _JsonDetailBlock extends StatelessWidget {
  const _JsonDetailBlock({
    required this.label,
    required this.value,
  });

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0F14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF30363D)),
        ),
        child: SelectableText(
          '$label:\n${_prettyJson(value)}',
          style: const TextStyle(
            color: Color(0xFFB7C0CC),
            fontFamily: 'monospace',
            fontSize: 11,
            height: 1.35,
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF7D8590),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFE6EDF3),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagnosticsSnapshot {
  const _DiagnosticsSnapshot({
    required this.rows,
    required this.runtimeLogUploadStats,
  });

  final List<_DiagnosticsRow> rows;
  final RuntimeLogUploadStats runtimeLogUploadStats;

  int get sentCount =>
      rows.where((row) => row.uploadState == 'uploaded').length;
  int get pendingCount => rows
      .where((row) => row.uploadState != 'uploaded' && !row.isFailed)
      .length;
  int get failedCount => rows.where((row) => row.isFailed).length;

  factory _DiagnosticsSnapshot.empty() {
    return _DiagnosticsSnapshot(
      rows: const <_DiagnosticsRow>[],
      runtimeLogUploadStats: RuntimeLogUploadStats.empty(),
    );
  }

  factory _DiagnosticsSnapshot.fromRecords({
    required List<RuntimeLogRecord> runtimeLogs,
    required RuntimeLogUploadStats runtimeLogUploadStats,
    required List<DeviceStateRecord> deviceStates,
    required List<DeviceLocationRecord> locations,
    required List<DeviceVitalRecord> vitals,
    required List<DeviceMetricRecord> metrics,
  }) {
    final rows = <_DiagnosticsRow>[
      ...runtimeLogs.map(_DiagnosticsRow.fromRuntimeLog),
      ...deviceStates.map(_DiagnosticsRow.fromDeviceState),
      ...locations.map(_DiagnosticsRow.fromLocation),
      ...vitals.map(_DiagnosticsRow.fromVital),
      ...metrics.map(_DiagnosticsRow.fromMetric),
    ];
    rows.sort(
        (left, right) => right.recordedAtIso.compareTo(left.recordedAtIso));
    return _DiagnosticsSnapshot(
      rows: rows,
      runtimeLogUploadStats: runtimeLogUploadStats,
    );
  }
}

class _DiagnosticsRow {
  const _DiagnosticsRow({
    required this.id,
    required this.sourceKind,
    required this.sourceLabel,
    required this.recordedAtIso,
    required this.level,
    required this.scope,
    required this.title,
    required this.tags,
    required this.context,
    required this.uploadState,
    required this.uploadedAtIso,
    required this.uploadAttemptCount,
    required this.error,
    required this.stackTrace,
  });

  final String id;
  final String sourceKind;
  final String sourceLabel;
  final String recordedAtIso;
  final String level;
  final String scope;
  final String title;
  final List<String> tags;
  final Map<String, Object?> context;
  final String uploadState;
  final String uploadedAtIso;
  final int uploadAttemptCount;
  final String? error;
  final String? stackTrace;

  bool get isFailed => uploadState.contains('failed') || uploadState == 'error';

  String get searchText => <String>[
        id,
        sourceKind,
        sourceLabel,
        recordedAtIso,
        level,
        scope,
        title,
        uploadState,
        uploadedAtIso,
        uploadAttemptCount.toString(),
        ...tags,
        context.toString(),
        error ?? '',
        stackTrace ?? '',
      ].join(' ').toLowerCase();

  factory _DiagnosticsRow.fromRuntimeLog(RuntimeLogRecord record) {
    final kind = _runtimeKind(record);
    final tags = _mergeTags(<String>[
      kind,
      'runtime',
      record.scope,
      ...record.tags,
    ]);
    return _DiagnosticsRow(
      id: record.id,
      sourceKind: kind,
      sourceLabel: '${_sourceKindLabel(kind)} log',
      recordedAtIso: record.recordedAtIso,
      level: record.level,
      scope: record.scope,
      title: record.message,
      tags: tags,
      context: record.context,
      uploadState: record.uploadState,
      uploadedAtIso: record.uploadedAtIso ?? '',
      uploadAttemptCount: record.uploadAttemptCount,
      error: record.error,
      stackTrace: record.stackTrace,
    );
  }

  factory _DiagnosticsRow.fromDeviceState(DeviceStateRecord record) {
    final title =
        record.syncState.trim().isEmpty ? record.statusText : record.syncState;
    return _DiagnosticsRow(
      id: record.id,
      sourceKind: 'device',
      sourceLabel: 'Device state',
      recordedAtIso: record.recordedAtIso,
      level: record.uploadState.contains('failed') ? 'warn' : 'info',
      scope: 'device_state',
      title: title.trim().isEmpty ? 'Device state snapshot' : title,
      tags: const <String>['device', 'layer', 'watch'],
      context: <String, Object?>{
        'wardId': record.wardId,
        'deviceId': record.deviceId,
        'sourceAdapterId': record.sourceAdapterId,
        'receivedAtIso': record.receivedAtIso,
        'isConnected': record.isConnected,
        'batteryPct': record.batteryPct,
        'statusText': record.statusText,
        'gattServiceCount': record.gattServiceCount,
        'gattCharacteristicCount': record.gattCharacteristicCount,
      },
      uploadState: record.uploadState,
      uploadedAtIso: '',
      uploadAttemptCount: 0,
      error: null,
      stackTrace: null,
    );
  }

  factory _DiagnosticsRow.fromLocation(DeviceLocationRecord record) {
    return _DiagnosticsRow(
      id: record.id,
      sourceKind: 'gps',
      sourceLabel: 'GPS record',
      recordedAtIso: record.measuredAtIso,
      level: record.uploadState.contains('failed') ? 'warn' : 'info',
      scope: 'location',
      title:
          '${record.coordinateLabel} · точность ${record.accuracyM.toStringAsFixed(0)} м',
      tags: const <String>['gps', 'location', 'database'],
      context: <String, Object?>{
        'wardId': record.wardId,
        'deviceId': record.deviceId,
        'sourceAdapterId': record.sourceAdapterId,
        'measuredAtIso': record.measuredAtIso,
        'receivedAtIso': record.receivedAtIso,
        'latitude': record.latitude,
        'longitude': record.longitude,
        'accuracyM': record.accuracyM,
        'provider': record.provider,
        'sourceAppVersion': record.sourceAppVersion,
        'sourceAppPackageName': record.sourceAppPackageName,
      },
      uploadState: record.uploadState,
      uploadedAtIso: '',
      uploadAttemptCount: 0,
      error: null,
      stackTrace: null,
    );
  }

  factory _DiagnosticsRow.fromVital(DeviceVitalRecord record) {
    return _DiagnosticsRow(
      id: record.id,
      sourceKind: 'health',
      sourceLabel: 'Health vital',
      recordedAtIso: record.measuredAtIso,
      level: record.uploadState.contains('failed') ? 'warn' : 'info',
      scope: 'vitals',
      title:
          'Pulse ${record.pulse} · SpO2 ${record.spo2} · battery ${record.batteryPct}%',
      tags: const <String>['health', 'vitals', 'database'],
      context: <String, Object?>{
        'wardId': record.wardId,
        'deviceId': record.deviceId,
        'sourceAdapterId': record.sourceAdapterId,
        'measuredAtIso': record.measuredAtIso,
        'receivedAtIso': record.receivedAtIso,
        'pulse': record.pulse,
        'spo2': record.spo2,
        'batteryPct': record.batteryPct,
        'sourcePackageName': record.sourcePackageName,
        'sourceLabel': record.sourceLabel,
        'sourceAppVersion': record.sourceAppVersion,
        'sourceAppPackageName': record.sourceAppPackageName,
      },
      uploadState: record.uploadState,
      uploadedAtIso: '',
      uploadAttemptCount: 0,
      error: null,
      stackTrace: null,
    );
  }

  factory _DiagnosticsRow.fromMetric(DeviceMetricRecord record) {
    final value = record.valueDouble ?? record.valueInt;
    return _DiagnosticsRow(
      id: record.id,
      sourceKind: 'health',
      sourceLabel: 'Health metric',
      recordedAtIso: record.measuredAtIso,
      level: record.uploadState.contains('failed') ? 'warn' : 'info',
      scope: 'metrics',
      title:
          '${record.metricKey}: ${value ?? 'нет значения'}${record.unit.trim().isEmpty ? '' : ' ${record.unit}'}',
      tags: const <String>['health', 'metrics', 'database'],
      context: <String, Object?>{
        'wardId': record.wardId,
        'deviceId': record.deviceId,
        'sourceAdapterId': record.sourceAdapterId,
        'metricKey': record.metricKey,
        'unit': record.unit,
        'measuredAtIso': record.measuredAtIso,
        'receivedAtIso': record.receivedAtIso,
        'valueInt': record.valueInt,
        'valueDouble': record.valueDouble,
        'windowStartIso': record.windowStartIso,
        'windowEndIso': record.windowEndIso,
        'sourcePackageName': record.sourcePackageName,
        'sourceLabel': record.sourceLabel,
        'sourceAppVersion': record.sourceAppVersion,
        'sourceAppPackageName': record.sourceAppPackageName,
      },
      uploadState: record.uploadState,
      uploadedAtIso: '',
      uploadAttemptCount: 0,
      error: null,
      stackTrace: null,
    );
  }

  static String _runtimeKind(RuntimeLogRecord record) {
    final text = <String>[
      record.scope,
      record.message,
      ...record.tags,
      record.context.toString(),
    ].join(' ').toLowerCase();

    if (_containsAny(text, const <String>['gps', 'location'])) {
      return 'gps';
    }
    if (_containsAny(text, const <String>[
      'health',
      'vital',
      'metric',
      'health connect',
      'health_connect',
    ])) {
      return 'health';
    }
    if (_containsAny(text, const <String>[
      'permission',
      'разреш',
      'access',
      'bluetooth',
      'notification',
    ])) {
      return 'permission';
    }
    if (_containsAny(text, const <String>[
      'upload',
      'runtime_logs',
      'sync ack',
      'chunk',
    ])) {
      return 'upload';
    }
    if (_containsAny(text, const <String>[
      'network',
      'http',
      'request',
      'response',
      '/api/',
    ])) {
      return 'network';
    }
    if (_containsAny(text, const <String>[
      'server',
      'policy',
      'bootstrap',
      'sync',
    ])) {
      return 'server';
    }
    if (_containsAny(text, const <String>['update', 'apk', 'installer'])) {
      return 'update';
    }
    if (_containsAny(text, const <String>[
      'watch',
      'device layer',
      'ble',
      'gatt',
      'pair',
      'scan',
      'collector',
      'layer',
    ])) {
      return 'layer';
    }
    if (_containsAny(text, const <String>['nav', 'navigate'])) {
      return 'navigation';
    }
    if (_containsAny(text, const <String>['db', 'database', 'sqlite'])) {
      return 'database';
    }
    return 'runtime';
  }

  static bool _containsAny(String haystack, List<String> needles) {
    return needles.any(haystack.contains);
  }

  static List<String> _mergeTags(Iterable<String> rawTags) {
    final result = <String>[];
    for (final raw in rawTags) {
      final normalized = raw.trim().toLowerCase().replaceAll('_', '-');
      if (normalized.isEmpty || result.contains(normalized)) {
        continue;
      }
      result.add(normalized);
    }
    return result;
  }

  static String _sourceKindLabel(String kind) {
    return switch (kind) {
      'gps' => 'GPS',
      'health' => 'Health',
      'device' => 'Device',
      'network' => 'Network',
      'upload' => 'Upload',
      'permission' => 'Permission',
      'server' => 'Server',
      'watch' => 'Watch',
      'layer' => 'Layer',
      'update' => 'Update',
      'navigation' => 'Navigation',
      'database' => 'Database',
      _ => 'Runtime',
    };
  }
}

String _uploadStateLabel(String state) {
  return switch (state) {
    'uploaded' => 'отправлено',
    'queued' => 'не отправлено',
    'failed_retryable' => 'ошибка отправки',
    '' => 'неизвестно',
    _ => state,
  };
}

String _nextUploadLabel(AppController controller) {
  if (!controller.settings.uploadEnabled) {
    return 'upload выключен';
  }
  final lastUploadIso = controller.serverSyncState.lastUploadAtIso.trim();
  final lastUploadAt = DateTime.tryParse(lastUploadIso)?.toUtc();
  if (lastUploadAt == null) {
    return 'сейчас';
  }
  final intervalSeconds = controller.settings.uploadIntervalSeconds < 1
      ? 1
      : controller.settings.uploadIntervalSeconds;
  final dueAt = lastUploadAt.add(Duration(seconds: intervalSeconds));
  final remaining = dueAt.difference(DateTime.now().toUtc());
  if (remaining.inMilliseconds <= 0) {
    return 'сейчас';
  }
  return 'через ${_formatDuration(remaining)}';
}

String _formatDuration(Duration duration) {
  final seconds = duration.inSeconds;
  if (seconds <= 0) {
    return '0с';
  }
  if (seconds >= 3600) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    return '$hoursч $minutesм';
  }
  if (seconds >= 60) {
    final minutes = seconds ~/ 60;
    final restSeconds = seconds % 60;
    return '$minutesм $restSecondsс';
  }
  return '$secondsс';
}

String _formatIsoLabel(String? isoString) {
  final parsed = DateTime.tryParse((isoString ?? '').trim());
  if (parsed == null) {
    return 'нет данных';
  }
  final local = parsed.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)} ${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}

String _prettyJson(Object? value) {
  try {
    return const JsonEncoder.withIndent('  ').convert(value);
  } catch (_) {
    return value.toString();
  }
}
