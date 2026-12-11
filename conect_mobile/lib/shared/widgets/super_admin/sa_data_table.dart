import 'package:flutter/material.dart';
import '../../../../core/theme/super_admin_theme.dart';

class SADataTable<T> extends StatelessWidget {
  final List<T> data;
  final List<SADataColumn<T>> columns;
  final Function(T item)? onRowTap;
  final bool isLoading;

  const SADataTable({
    super.key,
    required this.data,
    required this.columns,
    this.onRowTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 768;

    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48.0),
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary),
        ),
      );
    }

    if (data.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(48),
        alignment: Alignment.center,
        child: const Text(
          'No records found.',
          style: TextStyle(color: SuperAdminTheme.textMuted, fontSize: 14),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: SuperAdminTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SuperAdminTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: isMobile
          ? _buildMobileCards()
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: MediaQuery.of(context).size.width - 320,
                ),
                child: DataTable(
                  headingRowColor: MaterialStateProperty.all(
                    SuperAdminTheme.background,
                  ),
                  dataRowMinHeight: 64,
                  dataRowMaxHeight: 64,
                  columnSpacing: 24,
                  horizontalMargin: 24,
                  border: const TableBorder(
                    horizontalInside: BorderSide(
                      color: SuperAdminTheme.border,
                      width: 1,
                    ),
                  ),
                  columns: columns
                      .map((col) => DataColumn(
                            label: Text(
                              col.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: SuperAdminTheme.textPrimary,
                                fontSize: 13,
                              ),
                            ),
                          ))
                      .toList(),
                  rows: data.map((item) {
                    return DataRow(
                      onSelectChanged:
                          onRowTap != null ? (_) => onRowTap!(item) : null,
                      cells: columns
                          .map((col) => DataCell(col.builder(item)))
                          .toList(),
                    );
                  }).toList(),
                ),
              ),
            ),
    );
  }

  Widget _buildMobileCards() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: data.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        color: SuperAdminTheme.border,
      ),
      itemBuilder: (context, index) {
        final item = data[index];
        return InkWell(
          onTap: onRowTap != null ? () => onRowTap!(item) : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: columns
                  .map((col) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 100,
                              child: Text(
                                col.label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: SuperAdminTheme.textMuted,
                                ),
                              ),
                            ),
                            Expanded(child: col.builder(item)),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        );
      },
    );
  }
}

class SADataColumn<T> {
  final String label;
  final Widget Function(T item) builder;
  const SADataColumn({required this.label, required this.builder});
}
