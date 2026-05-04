import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';

enum AppPanelTone { normal, soft, accent, danger }

enum AppActionTone { primary, secondary, ghost, danger }

enum AppBadgeTone { online, warn, muted, critical }

Widget appPanel({
  required BuildContext context,
  String? eyebrow,
  String? title,
  String? body,
  required Widget child,
  AppPanelTone tone = AppPanelTone.normal,
}) {
  final colors = context.appColors;
  final gradient = switch (tone) {
    AppPanelTone.normal => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[colors.surface, colors.surfaceStrong],
      ),
    AppPanelTone.soft => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[colors.surfaceMuted, colors.surface],
      ),
    AppPanelTone.accent => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[colors.accentSoft, colors.surface],
      ),
    AppPanelTone.danger => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[colors.criticalSoft, colors.surfaceDanger],
      ),
  };

  return Container(
    padding: const EdgeInsets.all(AppTokens.space18),
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      border: Border.all(color: colors.line),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: colors.panelShadow,
          blurRadius: 32,
          offset: const Offset(0, 16),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (eyebrow != null || title != null || body != null) ...<Widget>[
          if (eyebrow != null)
            Text(
              eyebrow,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          if (title != null) ...<Widget>[
            const SizedBox(height: AppTokens.space8),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ],
          if (body != null) ...<Widget>[
            const SizedBox(height: AppTokens.space8),
            Text(body, style: Theme.of(context).textTheme.bodyMedium),
          ],
          const SizedBox(height: AppTokens.space14),
        ],
        child,
      ],
    ),
  );
}

Widget actionButton({
  required BuildContext context,
  required String label,
  required VoidCallback? onPressed,
  AppActionTone tone = AppActionTone.primary,
  bool expand = true,
}) {
  final colors = context.appColors;
  final style = switch (tone) {
    AppActionTone.primary => ElevatedButton.styleFrom(
        backgroundColor: colors.text,
        foregroundColor: colors.surfaceStrong,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    AppActionTone.secondary => OutlinedButton.styleFrom(
        backgroundColor: colors.fieldFill,
        foregroundColor: colors.text,
        side: BorderSide(color: colors.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    AppActionTone.ghost => OutlinedButton.styleFrom(
        foregroundColor: colors.textSoft,
        side: BorderSide(color: colors.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    AppActionTone.danger => ElevatedButton.styleFrom(
        backgroundColor: colors.signal,
        foregroundColor: colors.surfaceStrong,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
  };

  final child = switch (tone) {
    AppActionTone.primary || AppActionTone.danger => ElevatedButton(
        onPressed: onPressed,
        style: style,
        child: Text(label),
      ),
    AppActionTone.secondary || AppActionTone.ghost => OutlinedButton(
        onPressed: onPressed,
        style: style,
        child: Text(label),
      ),
  };

  if (!expand) {
    return child;
  }
  return SizedBox(width: double.infinity, child: child);
}

Widget metricTile({
  required BuildContext context,
  required String label,
  required String value,
  String? note,
}) {
  final colors = context.appColors;
  return Container(
    padding: const EdgeInsets.all(AppTokens.space16),
    decoration: BoxDecoration(
      color: colors.fieldFill,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      border: Border.all(color: colors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: AppTokens.space8),
        Text(value, style: Theme.of(context).textTheme.headlineMedium),
        if (note != null) ...<Widget>[
          const SizedBox(height: AppTokens.space8),
          Text(note, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    ),
  );
}

Widget adaptiveTileGrid({
  required List<Widget> children,
  int columns = 2,
  int compactColumns = 1,
  double gap = AppTokens.space12,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final crossAxisCount = constraints.maxWidth <= AppTokens.breakpointCompact
          ? compactColumns
          : columns;
      final itemWidth = crossAxisCount <= 1
          ? constraints.maxWidth
          : (constraints.maxWidth - (gap * (crossAxisCount - 1))) /
              crossAxisCount;

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: children
            .map((child) => SizedBox(width: itemWidth, child: child))
            .toList(),
      );
    },
  );
}

Widget statusBadge({
  required String label,
  AppBadgeTone tone = AppBadgeTone.muted,
}) {
  return Builder(
    builder: (context) {
      final appColors = context.appColors;
      final badgeColors = switch (tone) {
        AppBadgeTone.online => (appColors.successSoft, appColors.success),
        AppBadgeTone.warn => (appColors.warningSoft, appColors.warning),
        AppBadgeTone.muted => (appColors.line, appColors.textSoft),
        AppBadgeTone.critical => (appColors.criticalSoft, appColors.critical),
      };

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: badgeColors.$1,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            color: badgeColors.$2,
          ),
        ),
      );
    },
  );
}

InputDecoration _appFieldDecoration({
  required AppThemeColors colors,
  String? hint,
  required int maxLines,
}) {
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: colors.fieldFill,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 14,
      vertical: maxLines > 1 ? 14 : 16,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: colors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: colors.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: colors.accent),
    ),
  );
}

InputDecoration _appSelectDecoration(AppThemeColors colors) {
  return InputDecoration(
    filled: true,
    fillColor: colors.fieldFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: colors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: colors.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: colors.accent),
    ),
  );
}

Widget appTextField({
  required String label,
  required String initialValue,
  required ValueChanged<String> onChanged,
  String? hint,
  int maxLines = 1,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: colors.textSoft,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          TextFormField(
            initialValue: initialValue,
            onChanged: onChanged,
            maxLines: maxLines,
            style: TextStyle(color: colors.text),
            decoration: _appFieldDecoration(
              colors: colors,
              hint: hint,
              maxLines: maxLines,
            ),
          ),
          if (hint != null && maxLines == 1) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              hint,
              style: TextStyle(
                color: colors.textSoft,
                fontSize: 12,
              ),
            ),
          ],
        ],
      );
    },
  );
}

Widget appSelectField({
  required String label,
  required String value,
  required List<DropdownMenuItem<String>> items,
  required ValueChanged<String?> onChanged,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: colors.textSoft,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          DropdownButtonFormField<String>(
            value: value,
            items: items,
            onChanged: onChanged,
            dropdownColor: colors.surfaceStrong,
            style: TextStyle(color: colors.text),
            decoration: _appSelectDecoration(colors),
          ),
        ],
      );
    },
  );
}

Widget appToggleTile({
  required String label,
  String? hint,
  required bool value,
  required ValueChanged<bool> onChanged,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final colors = context.appColors;
      final isCompact = constraints.maxWidth <= AppTokens.breakpointCompact;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.fieldFill,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: colors.line),
        ),
        child: isCompact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _ToggleCopy(label: label, hint: hint),
                  const SizedBox(height: AppTokens.space10),
                  Switch.adaptive(
                    value: value,
                    onChanged: onChanged,
                    activeColor: colors.accent,
                  ),
                ],
              )
            : Row(
                children: <Widget>[
                  Expanded(child: _ToggleCopy(label: label, hint: hint)),
                  Switch.adaptive(
                    value: value,
                    onChanged: onChanged,
                    activeColor: colors.accent,
                  ),
                ],
              ),
      );
    },
  );
}

Widget detailRow({
  required String label,
  required String value,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: AppTokens.space12),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final colors = context.appColors;
        final isCompact = constraints.maxWidth <= AppTokens.breakpointCompact;

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  color: colors.textSoft,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppTokens.space4),
              Text(
                value,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 110,
              child: Text(
                label,
                style: TextStyle(
                  color: colors.textSoft,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

Widget appInfoStrip({
  required BuildContext context,
  required String title,
  required String body,
  AppPanelTone tone = AppPanelTone.soft,
}) {
  final appColors = context.appColors;
  final stripColors = switch (tone) {
    AppPanelTone.normal => (
        appColors.trustSoft,
        appColors.trust,
        appColors.text,
      ),
    AppPanelTone.soft => (
        appColors.accentSoft,
        appColors.accent,
        appColors.text,
      ),
    AppPanelTone.accent => (
        appColors.controlSoft,
        appColors.control,
        appColors.text,
      ),
    AppPanelTone.danger => (
        appColors.criticalSoft,
        appColors.critical,
        appColors.text,
      ),
  };

  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppTokens.space14),
    decoration: BoxDecoration(
      color: stripColors.$1,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      border: Border.all(color: appColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: stripColors.$2,
              ),
        ),
        const SizedBox(height: AppTokens.space8),
        Text(
          body,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: stripColors.$3,
              ),
        ),
      ],
    ),
  );
}

Widget appStepList({
  required List<String> items,
  bool ordered = false,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List<Widget>.generate(items.length, (index) {
          final marker = ordered ? '${index + 1}.' : '•';
          return Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.space10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 20,
                  child: Text(
                    marker,
                    style: TextStyle(
                      color: colors.textSoft,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    items[index],
                    style: TextStyle(
                      color: colors.text,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      );
    },
  );
}

class AppDisclosurePanel extends StatefulWidget {
  const AppDisclosurePanel({
    super.key,
    required this.title,
    required this.child,
    this.eyebrow,
    this.body,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final String? eyebrow;
  final String? body;
  final bool initiallyExpanded;

  @override
  State<AppDisclosurePanel> createState() => _AppDisclosurePanelState();
}

class _AppDisclosurePanelState extends State<AppDisclosurePanel> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(AppTokens.space14),
      decoration: BoxDecoration(
        color: colors.fieldFill,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (widget.eyebrow != null) ...<Widget>[
                      Text(
                        widget.eyebrow!,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppTokens.space4),
                    ],
                    Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (widget.body != null) ...<Widget>[
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        widget.body!,
                        style: TextStyle(
                          color: colors.textSoft,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.space12),
              actionButton(
                context: context,
                label: _expanded ? 'Свернуть' : 'Развернуть',
                expand: false,
                tone: AppActionTone.ghost,
                onPressed: () {
                  setState(() {
                    _expanded = !_expanded;
                  });
                },
              ),
            ],
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: AppTokens.space14),
              child: widget.child,
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 180),
          ),
        ],
      ),
    );
  }
}

class _ToggleCopy extends StatelessWidget {
  const _ToggleCopy({required this.label, this.hint});

  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: context.appColors.text,
          ),
        ),
        if (hint != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            hint!,
            style: TextStyle(color: context.appColors.textSoft, fontSize: 13),
          ),
        ],
      ],
    );
  }
}
