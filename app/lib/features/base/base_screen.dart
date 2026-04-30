import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/flash_message.dart';
import '../../core/runtime/app_debug_console.dart';
import '../../core/state/app_controller.dart';
import '../../core/state/app_scope.dart';
import '../widgets/web_apk_download_strip.dart';
import '../screens/app_routes.dart';

enum ScreenBranch { neutral, control, trust, signal }

enum ScreenDataMode { real }

void _dismissKeyboardOnPointerDown(PointerDownEvent event) {
  final currentFocus = FocusManager.instance.primaryFocus;
  final focusContext = currentFocus?.context;
  if (currentFocus == null || focusContext == null) {
    return;
  }

  if (focusContext.widget is! EditableText) {
    return;
  }

  final renderObject = focusContext.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) {
    currentFocus.unfocus();
    return;
  }

  final localOffset = renderObject.globalToLocal(event.position);
  final bounds = Offset.zero & renderObject.size;
  if (!bounds.contains(localOffset)) {
    currentFocus.unfocus();
  }
}

abstract class BaseScreen extends StatelessWidget {
  const BaseScreen({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    required this.onBack,
  });

  final String currentRoute;
  final ValueChanged<String> onNavigate;
  final VoidCallback? onBack;

  String get title;
  String get subtitle;
  String get kicker;
  String get step;
  ScreenBranch get branch => ScreenBranch.neutral;
  ScreenDataMode resolveDataMode(AppController controller) =>
      ScreenDataMode.real;

  Widget buildBody(BuildContext context, AppController controller);

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final accent = switch (branch) {
      ScreenBranch.neutral => AppTokens.accent,
      ScreenBranch.control => AppTokens.control,
      ScreenBranch.trust => AppTokens.trust,
      ScreenBranch.signal => AppTokens.signal,
    };
    final accentSoft = switch (branch) {
      ScreenBranch.neutral => AppTokens.accentSoft,
      ScreenBranch.control => const Color(0x1F516B7B),
      ScreenBranch.trust => const Color(0x1F8A6A53),
      ScreenBranch.signal => const Color(0x24A55346),
    };

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _dismissKeyboardOnPointerDown,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppTokens.bgTop, AppTokens.bgBottom],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, viewport) {
                final showPreviewChrome =
                    viewport.maxWidth >= AppTokens.breakpointDesktop;
                final outerPadding = EdgeInsets.symmetric(
                  horizontal: showPreviewChrome ? 28 : 0,
                  vertical: showPreviewChrome ? 36 : 0,
                );
                final shellWidth = showPreviewChrome
                    ? math
                        .min(
                          viewport.maxWidth - outerPadding.horizontal,
                          AppTokens.phoneWidthWide,
                        )
                        .toDouble()
                    : viewport.maxWidth;
                final shellHeight = showPreviewChrome
                    ? math
                        .max(
                          680.0,
                          viewport.maxHeight - outerPadding.vertical,
                        )
                        .toDouble()
                    : viewport.maxHeight;
                final phoneRadius =
                    showPreviewChrome ? AppTokens.radiusPhone : 0.0;
                final bodyHorizontalPadding = showPreviewChrome ? 14.0 : 18.0;
                final headerHorizontalPadding = showPreviewChrome ? 10.0 : 0.0;
                final bodyTopPadding = showPreviewChrome ? 4.0 : 10.0;
                final bodyBottomPadding = showPreviewChrome ? 0.0 : 12.0;

                return Stack(
                  children: <Widget>[
                    const _Halo(
                      alignment: Alignment.topRight,
                      color: Color(0xB8C5D6D0),
                      size: 280,
                      offset: Offset(90, -120),
                    ),
                    const _Halo(
                      alignment: Alignment.bottomLeft,
                      color: Color(0xC7DECEBF),
                      size: 320,
                      offset: Offset(-110, 130),
                    ),
                    Align(
                      child: Padding(
                        padding: outerPadding,
                        child: SizedBox(
                          width: shellWidth,
                          height: shellHeight,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppTokens.device,
                              borderRadius: BorderRadius.circular(phoneRadius),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.75),
                                width: showPreviewChrome ? 1 : 0,
                              ),
                              boxShadow: showPreviewChrome
                                  ? const <BoxShadow>[
                                      BoxShadow(
                                        color: Color(0x2E2F2923),
                                        blurRadius: 72,
                                        offset: Offset(0, 28),
                                      ),
                                    ]
                                  : const <BoxShadow>[],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(phoneRadius),
                              child: Material(
                                color: Colors.transparent,
                                child: Stack(
                                  children: <Widget>[
                                    Column(
                                      children: <Widget>[
                                        if (showPreviewChrome) ...<Widget>[
                                          Container(
                                            width: 124,
                                            height: 30,
                                            margin:
                                                const EdgeInsets.only(top: 10),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1A1E21),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                22, 16, 22, 10),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: <Widget>[
                                                const Text(
                                                  '9:41',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.5,
                                                    color: Color(0xB8172229),
                                                  ),
                                                ),
                                                Row(
                                                  children:
                                                      List<Widget>.generate(
                                                    3,
                                                    (index) => Container(
                                                      width: index == 0
                                                          ? 8
                                                          : index == 1
                                                              ? 15
                                                              : 22,
                                                      height:
                                                          index == 2 ? 10 : 8,
                                                      margin:
                                                          const EdgeInsets.only(
                                                              left: 6),
                                                      decoration: BoxDecoration(
                                                        color: const Color(
                                                            0xB8172229),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(999),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                        Expanded(
                                          child: Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              bodyHorizontalPadding,
                                              bodyTopPadding,
                                              bodyHorizontalPadding,
                                              bodyBottomPadding,
                                            ),
                                            child: Column(
                                              children: <Widget>[
                                                Expanded(
                                                  child: LayoutBuilder(
                                                    builder:
                                                        (context, constraints) {
                                                      return SingleChildScrollView(
                                                        padding:
                                                            EdgeInsets.fromLTRB(
                                                          showPreviewChrome
                                                              ? 10
                                                              : 0,
                                                          0,
                                                          showPreviewChrome
                                                              ? 10
                                                              : 0,
                                                          18,
                                                        ),
                                                        child: ConstrainedBox(
                                                          constraints:
                                                              BoxConstraints(
                                                            minHeight:
                                                                constraints
                                                                    .maxHeight,
                                                          ),
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: <Widget>[
                                                              Padding(
                                                                padding:
                                                                    EdgeInsets
                                                                        .fromLTRB(
                                                                  headerHorizontalPadding,
                                                                  18,
                                                                  headerHorizontalPadding,
                                                                  12,
                                                                ),
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: <Widget>[
                                                                    Row(
                                                                      children: <Widget>[
                                                                        Expanded(
                                                                          child:
                                                                              Align(
                                                                            alignment:
                                                                                Alignment.centerLeft,
                                                                            child: onBack != null
                                                                                ? TextButton(
                                                                                    onPressed: onBack,
                                                                                    style: TextButton.styleFrom(
                                                                                      backgroundColor: Colors.white.withOpacity(0.62),
                                                                                      foregroundColor: AppTokens.textSoft,
                                                                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                                                                      shape: RoundedRectangleBorder(
                                                                                        borderRadius: BorderRadius.circular(999),
                                                                                        side: const BorderSide(color: AppTokens.line),
                                                                                      ),
                                                                                    ),
                                                                                    child: const Text(
                                                                                      'Назад',
                                                                                    ),
                                                                                  )
                                                                                : Container(
                                                                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                                                                    decoration: BoxDecoration(
                                                                                      color: accentSoft,
                                                                                      borderRadius: BorderRadius.circular(999),
                                                                                    ),
                                                                                    child: Text(
                                                                                      'watch guard',
                                                                                      style: TextStyle(
                                                                                        color: accent,
                                                                                        fontSize: 12,
                                                                                        fontWeight: FontWeight.w800,
                                                                                        letterSpacing: 1.0,
                                                                                      ),
                                                                                    ),
                                                                                  ),
                                                                          ),
                                                                        ),
                                                                        const SizedBox(
                                                                            width:
                                                                                AppTokens.space12),
                                                                        Container(
                                                                          padding: const EdgeInsets
                                                                              .symmetric(
                                                                              horizontal: 14,
                                                                              vertical: 10),
                                                                          decoration:
                                                                              BoxDecoration(
                                                                            color:
                                                                                Colors.white.withOpacity(0.62),
                                                                            borderRadius:
                                                                                BorderRadius.circular(999),
                                                                            border:
                                                                                Border.all(color: AppTokens.line),
                                                                          ),
                                                                          child:
                                                                              Text(
                                                                            step,
                                                                            style:
                                                                                const TextStyle(
                                                                              color: AppTokens.textSoft,
                                                                              fontSize: 12,
                                                                              fontWeight: FontWeight.w800,
                                                                              letterSpacing: 1.0,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                    const SizedBox(
                                                                        height:
                                                                            AppTokens.space14),
                                                                    Wrap(
                                                                      spacing:
                                                                          AppTokens
                                                                              .space8,
                                                                      runSpacing:
                                                                          AppTokens
                                                                              .space8,
                                                                      crossAxisAlignment:
                                                                          WrapCrossAlignment
                                                                              .center,
                                                                      children: <Widget>[
                                                                        Text(
                                                                          kicker,
                                                                          style:
                                                                              TextStyle(
                                                                            color:
                                                                                accent,
                                                                            fontSize:
                                                                                11,
                                                                            fontWeight:
                                                                                FontWeight.w900,
                                                                            letterSpacing:
                                                                                1.2,
                                                                          ),
                                                                        ),
                                                                        _DataModeChip(
                                                                          mode:
                                                                              resolveDataMode(
                                                                            controller,
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                    const SizedBox(
                                                                        height:
                                                                            AppTokens.space8),
                                                                    Text(
                                                                      title,
                                                                      style: Theme.of(
                                                                              context)
                                                                          .textTheme
                                                                          .displaySmall,
                                                                    ),
                                                                    const SizedBox(
                                                                        height:
                                                                            AppTokens.space8),
                                                                    Text(
                                                                      subtitle,
                                                                      style: Theme.of(
                                                                              context)
                                                                          .textTheme
                                                                          .bodyLarge
                                                                          ?.copyWith(
                                                                            color:
                                                                                AppTokens.textSoft,
                                                                          ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                              buildBody(
                                                                context,
                                                                controller,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        _BottomNav(
                                          currentRoute: currentRoute,
                                          onNavigate: onNavigate,
                                        ),
                                      ],
                                    ),
                                    if (controller.flash != null)
                                      Positioned(
                                        left: showPreviewChrome ? 22 : 18,
                                        right: showPreviewChrome ? 22 : 18,
                                        bottom: showPreviewChrome ? 88 : 82,
                                        child: IgnorePointer(
                                          child: _FlashToast(
                                            message: controller.flash!,
                                          ),
                                        ),
                                      ),
                                    Positioned(
                                      top: showPreviewChrome ? 82 : 10,
                                      right: showPreviewChrome ? 22 : 14,
                                      child: _AppVersionBadge(
                                        label: controller.appVersionBadgeLabel,
                                        hasUpdate: controller
                                            .appUpdateState.updateAvailable,
                                        onTap: () {
                                          AppDebugConsole.action(
                                            'Debug console opened from version badge.',
                                          );
                                          unawaited(
                                            AppDebugConsole.open(context),
                                          );
                                        },
                                      ),
                                    ),
                                    Positioned(
                                      left: showPreviewChrome ? 22 : 14,
                                      bottom: showPreviewChrome ? 48 : 42,
                                      child: _ServerSyncBadge(
                                        isAvailable: !controller
                                            .showServerUnavailableBadge,
                                        compactLabel: controller
                                                .showServerUnavailableBadge
                                            ? 'сервер off'
                                            : _compactSyncLabel(
                                                controller
                                                    .lastSuccessfulServerSyncIso,
                                              ),
                                        expandedLabel: controller
                                                .showServerUnavailableBadge
                                            ? controller.serverUnavailableLabel
                                            : _expandedSyncLabel(
                                                controller
                                                    .lastSuccessfulServerSyncIso,
                                                controller.serverSyncState
                                                    .lastUploadStatus,
                                              ),
                                        onTap: controller.refreshServerSyncNow,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

String _compactSyncLabel(String isoString) {
  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) {
    return 'sync --';
  }
  final local = parsed.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return 'sync ${two(local.day)}.${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
}

String _expandedSyncLabel(String isoString, String status) {
  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) {
    return 'Синхронизации ещё не было';
  }
  final local = parsed.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  final date =
      '${two(local.day)}.${two(local.month)}.${local.year} ${two(local.hour)}:${two(local.minute)}';
  final trimmedStatus = status.trim();
  if (trimmedStatus.isEmpty) {
    return 'Синхронизация: $date';
  }
  return 'Синхронизация: $date · $trimmedStatus';
}

class _AppVersionBadge extends StatelessWidget {
  const _AppVersionBadge({
    required this.label,
    required this.hasUpdate,
    required this.onTap,
  });

  final String label;
  final bool hasUpdate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(999);
    return Semantics(
      button: true,
      label: 'Открыть журнал приложения',
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: Ink(
          decoration: BoxDecoration(
            color: hasUpdate
                ? AppTokens.warning.withOpacity(0.96)
                : Colors.white.withOpacity(0.72),
            borderRadius: borderRadius,
            border: Border.all(color: AppTokens.line.withOpacity(0.75)),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    color: hasUpdate ? AppTokens.text : AppTokens.textSoft,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ServerSyncBadge extends StatefulWidget {
  const _ServerSyncBadge({
    required this.isAvailable,
    required this.compactLabel,
    required this.expandedLabel,
    required this.onTap,
  });

  final bool isAvailable;
  final String compactLabel;
  final String expandedLabel;
  final Future<void> Function() onTap;

  @override
  State<_ServerSyncBadge> createState() => _ServerSyncBadgeState();
}

class _ServerSyncBadgeState extends State<_ServerSyncBadge> {
  bool _expanded = false;
  bool _refreshing = false;

  Future<void> _handleTap() async {
    if (_refreshing) {
      return;
    }
    if (_expanded) {
      AppDebugConsole.action(
        'Server status badge collapsed.',
        scope: 'sync',
      );
      setState(() => _expanded = false);
      return;
    }
    AppDebugConsole.action(
      'Server status badge tapped; manual sync check requested.',
      scope: 'sync',
    );
    setState(() {
      _expanded = true;
      _refreshing = true;
    });
    try {
      await widget.onTap();
    } finally {
      if (mounted) {
        setState(() => _refreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final background = widget.isAvailable
        ? Colors.white.withOpacity(0.76)
        : AppTokens.signal.withOpacity(0.95);
    final foreground = widget.isAvailable ? AppTokens.textSoft : Colors.white;
    final borderColor = widget.isAvailable
        ? AppTokens.line.withOpacity(0.72)
        : Colors.white.withOpacity(0.28);

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(999),
      elevation: widget.isAvailable ? 0 : 8,
      child: InkWell(
        onTap: () => unawaited(_handleTap()),
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: BoxConstraints(maxWidth: _expanded ? 260 : 112),
          padding: EdgeInsets.symmetric(
            horizontal: _expanded ? 11 : 8,
            vertical: _expanded ? 8 : 5,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            _refreshing
                ? 'Обновление...'
                : _expanded
                    ? widget.expandedLabel
                    : widget.compactLabel,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              color: foreground,
              fontSize: _expanded ? 11 : 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.currentRoute,
    required this.onNavigate,
  });

  final String currentRoute;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    const items = <_NavItem>[
      _NavItem(AppRoutes.profile, 'Профиль'),
      _NavItem(AppRoutes.data, 'Данные'),
      _NavItem(AppRoutes.watch, 'Часы'),
      _NavItem(AppRoutes.gps, 'GPS'),
    ];

    return Material(
      color: Colors.white.withOpacity(0.82),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTokens.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    constraints.maxWidth <= AppTokens.breakpointCompact ? 2 : 4;
                final itemWidth = (constraints.maxWidth -
                        (AppTokens.space8 * (columns - 1))) /
                    columns;

                return Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space8,
                  children: items.map((item) {
                    final isActive = item.matches(currentRoute);
                    return SizedBox(
                      width: itemWidth,
                      child: Material(
                        color: isActive
                            ? const Color(0x1F3C6660)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onNavigate(item.route),
                          child: SizedBox(
                            height: 48,
                            child: Center(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  color: isActive
                                      ? AppTokens.accent
                                      : AppTokens.textSoft,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const WebApkDownloadStrip(),
          ],
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.route, this.label);

  final String route;
  final String label;

  bool matches(String currentRoute) => currentRoute == route;
}

class _FlashToast extends StatelessWidget {
  const _FlashToast({required this.message});

  final FlashMessage message;

  @override
  Widget build(BuildContext context) {
    final background = switch (message.tone) {
      FlashTone.info || FlashTone.success => AppTokens.surfaceSuccess,
      FlashTone.danger => AppTokens.surfaceDanger,
    };

    final heading = switch (message.tone) {
      FlashTone.info || FlashTone.success => 'Статус',
      FlashTone.danger => 'Тревога',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppTokens.line),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x241B242B),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            heading.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(message.text),
        ],
      ),
    );
  }
}

class _DataModeChip extends StatelessWidget {
  const _DataModeChip({required this.mode});

  final ScreenDataMode mode;

  @override
  Widget build(BuildContext context) {
    final (background, border, text, label) = switch (mode) {
      ScreenDataMode.real => (
          const Color(0x1A46725F),
          const Color(0x2546725F),
          AppTokens.success,
          'real data',
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: text,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo({
    required this.alignment,
    required this.color,
    required this.size,
    required this.offset,
  });

  final Alignment alignment;
  final Color color;
  final double size;
  final Offset offset;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Transform.translate(
        offset: Offset(offset.dx,
            alignment == Alignment.topRight ? offset.dy : -offset.dy),
        child: IgnorePointer(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
