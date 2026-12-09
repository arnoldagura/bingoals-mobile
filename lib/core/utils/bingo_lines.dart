/// Positions that belong to a fully completed row, column or diagonal.
Set<int> completedLinePositions(Set<int> completed, int size) {
  final indexes = List.generate(size, (i) => i);
  final lines = [
    for (final r in indexes) [for (final c in indexes) r * size + c],
    for (final c in indexes) [for (final r in indexes) r * size + c],
    [for (final i in indexes) i * size + i],
    [for (final i in indexes) i * size + size - 1 - i],
  ];
  return {
    for (final line in lines)
      if (line.every(completed.contains)) ...line,
  };
}
