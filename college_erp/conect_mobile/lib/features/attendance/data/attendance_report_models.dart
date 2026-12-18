class AttendanceReport {
  const AttendanceReport({
    required this.report,
    required this.filters,
    required this.summary,
    required this.rows,
    this.generatedAt,
  });

  final String report;
  final Map<String, dynamic> filters;
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> rows;
  final String? generatedAt;

  factory AttendanceReport.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'];
    final rows = <Map<String, dynamic>>[];
    if (rawRows is List) {
      for (final item in rawRows) {
        if (item is Map) {
          rows.add(item.cast<String, dynamic>());
        }
      }
    }
    final rawSummary = json['summary'];
    final summary = rawSummary is Map
        ? rawSummary.cast<String, dynamic>()
        : <String, dynamic>{};
    final rawFilters = json['filters'];
    final filters = rawFilters is Map
        ? rawFilters.cast<String, dynamic>()
        : <String, dynamic>{};

    return AttendanceReport(
      report: json['report']?.toString() ?? 'report',
      filters: filters,
      summary: summary,
      rows: rows,
      generatedAt: json['generatedAt']?.toString(),
    );
  }
}