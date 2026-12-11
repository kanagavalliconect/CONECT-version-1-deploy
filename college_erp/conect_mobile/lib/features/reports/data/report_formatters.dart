import 'package:intl/intl.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹ ', decimalDigits: 0);
final _dateFmt = DateFormat('dd-MM-yyyy');
final _timeFmt = DateFormat('hh:mm a');

String fmtCurrency(num v) => _currencyFmt.format(v);
String fmtDate(DateTime d) => _dateFmt.format(d);
String fmtTime(DateTime d) => _timeFmt.format(d);

String titleCase(String s) {
  if (s.isEmpty) return s;
  return s.split(' ').map((w) {
    if (w.isEmpty) return w;
    return w[0].toUpperCase() + w.substring(1).toLowerCase();
  }).join(' ');
}

String fmtFeeType(String s) => titleCase(s.replaceAll('_', ' '));
String fmtDept(String s) => titleCase(s);
String fmtCourse(String s) => titleCase(s);