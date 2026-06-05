import 'package:flutter/material.dart';
import 'package:stumptrac/theme/app_theme.dart';

/// A column definition for the stat table
class StatColumn {
  final String header;
  final String Function(int index) valueBuilder;
  final Color? textColor;
  final double flex;
  final TextAlign align;

  StatColumn({
    required this.header,
    required this.valueBuilder,
    this.textColor,
    this.flex = 1,
    this.align = TextAlign.center,
  });
}

class StatTable extends StatelessWidget {
  final List<StatColumn> columns;
  final int rowCount;
  final bool showIndex;

  const StatTable({
    super.key,
    required this.columns,
    required this.rowCount,
    this.showIndex = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.surfaceBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          ),
          child: Row(
            children: [
              if (showIndex)
                SizedBox(
                  width: 30,
                  child: Text('#', style: AppTheme.caption.copyWith(fontWeight: FontWeight.w700)),
                ),
              ...columns.map((col) => Expanded(
                    flex: col.flex.round(),
                    child: Text(
                      col.header,
                      textAlign: col.align,
                      style: AppTheme.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  )),
            ],
          ),
        ),
        // Data rows
        ...List.generate(rowCount, (index) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: index % 2 == 0
                  ? AppTheme.cardBg
                  : AppTheme.cardBg.withValues(alpha: 0.7),
              border: Border(
                bottom: BorderSide(
                  color: AppTheme.surfaceBg.withValues(alpha: 0.5),
                  width: 0.5,
                ),
              ),
            ),
            child: Row(
              children: [
                if (showIndex)
                  SizedBox(
                    width: 30,
                    child: Text(
                      '${index + 1}',
                      style: AppTheme.caption.copyWith(fontSize: 12),
                    ),
                  ),
                ...columns.map((col) => Expanded(
                      flex: col.flex.round(),
                      child: Text(
                        col.valueBuilder(index),
                        textAlign: col.align,
                        style: AppTheme.bodyText.copyWith(
                          fontSize: 13,
                          color: col.textColor ?? AppTheme.textWhite,
                          fontWeight: col.textColor != null
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    )),
              ],
            ),
          );
        }),
      ],
    );
  }
}
