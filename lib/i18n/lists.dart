import 'package:chessdex/i18n/i18n.dart';

/// Items in a running list: "d4, e4, d5".
String listJoin(Iterable<String> items) => _fold(
  items,
  (list, last) => tr('{list}, {last}', {'list': list, 'last': last}),
);

/// Every item joined by "and": "d5 and e5".
String andJoin(Iterable<String> items) =>
    _fold(items, (a, b) => tr('{a} and {b}', {'a': a, 'b': b}));

/// Every item joined by "or": "a8 or h1".
String orJoin(Iterable<String> items) =>
    _fold(items, (a, b) => tr('{a} or {b}', {'a': a, 'b': b}));

String _fold(Iterable<String> items, String Function(String, String) join) {
  final list = items.toList();
  if (list.isEmpty) return '';
  return list.skip(1).fold(list.first, join);
}
