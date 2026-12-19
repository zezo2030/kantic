/// Branches a QR works at when the offer or plan opens it beyond its own one.
class QrScope {
  const QrScope({required this.allBranches, this.branches = const []});

  final bool allBranches;
  final List<({String ar, String en})> branches;

  /// Null when the QR is for its own branch only.
  static QrScope? fromJson(Map<String, dynamic> json) {
    final ids = json['qrBranchIds'];
    if (ids is! List || ids.isEmpty) return null;
    if (ids.contains('*')) return const QrScope(allBranches: true);
    final raw = json['qrBranches'];
    final branches = [
      if (raw is List)
        for (final b in raw.whereType<Map>())
          (
            ar: (b['name_ar'] ?? b['name_en'] ?? '').toString(),
            en: (b['name_en'] ?? b['name_ar'] ?? '').toString(),
          ),
    ];
    return branches.isEmpty
        ? null
        : QrScope(allBranches: false, branches: branches);
  }

  String names({required bool arabic}) => branches
      .map((b) => arabic ? b.ar : b.en)
      .join(arabic ? '، ' : ', ');
}
