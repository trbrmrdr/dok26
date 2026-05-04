import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';

enum LayerButtonTone { filled, outline, subtle, danger }

Widget layerSection({
  required BuildContext context,
  required String title,
  String? subtitle,
  required Widget child,
  bool initiallyExpanded = false,
  bool isEmpty = false,
  String? emptySubtitle,
}) {
  final colors = context.appColors;
  final effectiveSubtitle =
      isEmpty ? (emptySubtitle ?? subtitle ?? 'Данных пока нет.') : subtitle;
  final contentOpacity = isEmpty ? 0.48 : 1.0;
  final titleColor = isEmpty ? colors.textSoft : colors.text;
  final subtitleColor =
      isEmpty ? colors.textSoft.withOpacity(0.72) : colors.textSoft;

  return Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: Opacity(
      opacity: contentOpacity,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: isEmpty
              ? colors.surfaceMuted.withOpacity(0.62)
              : colors.fieldFill,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(
            color: isEmpty ? colors.line.withOpacity(0.7) : colors.line,
          ),
        ),
        child: ExpansionTile(
          enabled: !isEmpty,
          initiallyExpanded: !isEmpty && initiallyExpanded,
          maintainState: true,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space16,
            vertical: AppTokens.space8,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppTokens.space16,
            0,
            AppTokens.space16,
            AppTokens.space16,
          ),
          trailing: isEmpty
              ? Icon(
                  Icons.remove_circle_outline,
                  color: colors.textSoft,
                  size: 20,
                )
              : null,
          title: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: titleColor,
                  fontWeight: FontWeight.w800,
                ),
          ),
          subtitle: effectiveSubtitle == null
              ? null
              : Text(
                  effectiveSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: subtitleColor,
                        height: 1.35,
                      ),
                ),
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: child,
            ),
          ],
        ),
      ),
    ),
  );
}

Widget layerGroup(List<Widget> children) {
  if (children.isEmpty) {
    return const SizedBox.shrink();
  }
  return Builder(
    builder: (context) => Column(
      children: List<Widget>.generate(children.length * 2 - 1, (index) {
        if (index.isEven) {
          return children[index ~/ 2];
        }
        return Divider(
          height: 1,
          color: context.appColors.line,
        );
      }),
    ),
  );
}

Widget layerTile({
  required String title,
  String? subtitle,
  String? trailing,
  Widget? trailingWidget,
  VoidCallback? onTap,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      final trailingContent = trailingWidget ??
          (trailing == null
              ? null
              : Text(
                  trailing,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: colors.textSoft,
                    fontWeight: FontWeight.w700,
                  ),
                ));

      final content = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.space12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: colors.textSoft,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingContent != null) ...<Widget>[
              const SizedBox(width: AppTokens.space12),
              Flexible(
                child: Align(
                  alignment: Alignment.topRight,
                  child: trailingContent,
                ),
              ),
            ],
          ],
        ),
      );

      if (onTap == null) {
        return content;
      }

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: content,
        ),
      );
    },
  );
}

Widget layerSwitchTile({
  required String title,
  String? subtitle,
  required bool value,
  required ValueChanged<bool> onChanged,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      return SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(
          title,
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: TextStyle(
                  color: colors.textSoft,
                  height: 1.4,
                ),
              ),
        value: value,
        onChanged: onChanged,
        activeColor: colors.accent,
      );
    },
  );
}

Widget layerActionButton({
  required String label,
  required VoidCallback? onPressed,
  LayerButtonTone tone = LayerButtonTone.filled,
  bool expand = true,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      final style = switch (tone) {
        LayerButtonTone.filled => FilledButton.styleFrom(
            backgroundColor: colors.text,
            foregroundColor: colors.surfaceStrong,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
          ),
        LayerButtonTone.outline => OutlinedButton.styleFrom(
            foregroundColor: colors.text,
            minimumSize: const Size.fromHeight(48),
            side: BorderSide(color: colors.lineStrong),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
          ),
        LayerButtonTone.subtle => FilledButton.styleFrom(
            backgroundColor: colors.accentSoft,
            foregroundColor: colors.accent,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
          ),
        LayerButtonTone.danger => FilledButton.styleFrom(
            backgroundColor: colors.signal,
            foregroundColor: colors.surfaceStrong,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
          ),
      };

      final button = switch (tone) {
        LayerButtonTone.outline => OutlinedButton(
            onPressed: onPressed,
            style: style,
            child: Text(label),
          ),
        _ => FilledButton(
            onPressed: onPressed,
            style: style,
            child: Text(label),
          ),
      };

      return expand ? SizedBox(width: double.infinity, child: button) : button;
    },
  );
}

Widget layerTextField({
  required String label,
  required String initialValue,
  required ValueChanged<String> onChanged,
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
          const SizedBox(height: AppTokens.space8),
          TextFormField(
            initialValue: initialValue,
            onChanged: onChanged,
            maxLines: maxLines,
            style: TextStyle(color: colors.text),
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.fieldFill,
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppTokens.space14,
                vertical: maxLines > 1 ? AppTokens.space14 : AppTokens.space16,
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
            ),
          ),
        ],
      );
    },
  );
}

Widget layerSelectField({
  required String label,
  required String value,
  required List<DropdownMenuItem<String>> items,
  required ValueChanged<String?> onChanged,
}) {
  final selectedValue = items.any((item) => item.value == value) ? value : null;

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
          const SizedBox(height: AppTokens.space8),
          DropdownButtonFormField<String>(
            value: value.isEmpty ? null : selectedValue,
            items: items,
            onChanged: onChanged,
            dropdownColor: colors.surfaceStrong,
            style: TextStyle(color: colors.text),
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.fieldFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space14,
                vertical: AppTokens.space16,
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
            ),
          ),
        ],
      );
    },
  );
}

Widget layerStepperTile({
  required String title,
  String? subtitle,
  required int value,
  required VoidCallback onDecrease,
  required VoidCallback onIncrease,
  String? suffix,
}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          title,
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: TextStyle(
                  color: colors.textSoft,
                  height: 1.4,
                ),
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              onPressed: onDecrease,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              suffix == null ? '$value' : '$value$suffix',
              style: TextStyle(
                color: colors.text,
                fontWeight: FontWeight.w800,
              ),
            ),
            IconButton(
              onPressed: onIncrease,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      );
    },
  );
}

Widget layerTag(String label, {Color? background, Color? foreground}) {
  return Builder(
    builder: (context) {
      final colors = context.appColors;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: background ?? colors.accentSoft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foreground ?? colors.accent,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      );
    },
  );
}

Widget layerMiniChart({
  required BuildContext context,
  required String title,
  required List<int> values,
  String? emptyLabel,
  bool lowerIsBetter = false,
}) {
  final colors = context.appColors;
  if (values.isEmpty) {
    return layerSection(
      context: context,
      title: title,
      subtitle: emptyLabel ?? 'Данных пока нет.',
      isEmpty: true,
      child: const SizedBox.shrink(),
    );
  }

  final maxValue = values.reduce((left, right) => left > right ? left : right);

  return layerSection(
    context: context,
    title: title,
    subtitle: lowerIsBetter
        ? 'Меньше столбец — лучше качество.'
        : 'График последних значений.',
    child: SizedBox(
      height: 116,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: values.map((value) {
          final ratio = maxValue <= 0 ? 0.12 : value / maxValue;
          final barColor = lowerIsBetter
              ? (value <= maxValue / 2 ? colors.success : colors.warning)
              : colors.accent;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '$value',
                    style: TextStyle(
                      color: colors.textSoft,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 80 * (ratio.clamp(0.12, 1.0)),
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(growable: false),
      ),
    ),
  );
}
