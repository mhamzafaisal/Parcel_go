/// List ko [size] size ke tukdon mein todta hai.
List<List<T>> chunked<T>(List<T> items, int size) {
  if (size < 1) throw RangeError.value(size, 'size', 'Must be positive');
  final result = <List<T>>[];
  for (var i = 0; i < items.length; i += size) {
    final end = i + size > items.length ? items.length : i + size;
    result.add(items.sublist(i, end));
  }
  return result;
}
