/// A ready event package from GET /events/config: a fixed price covering a
/// number of children and some services, plus a price per extra child.
class EventPackage {
  const EventPackage({
    required this.id,
    required this.name,
    required this.eventType,
    required this.basePrice,
    required this.includedPersons,
    required this.extraPersonPrice,
    required this.maxPersons,
    this.items = const [],
    this.description,
  });

  final String id;
  final String name;
  final String eventType;
  final num basePrice;
  final int includedPersons;
  final num extraPersonPrice;
  final int maxPersons;
  final List<String> items;
  final String? description;

  /// Packages of [config] offered for [eventType].
  static List<EventPackage> listFrom(
    Map<String, dynamic> config,
    String? eventType,
  ) {
    final raw = config['packages'];
    if (raw is! List || eventType == null) return const [];
    return raw
        .whereType<Map>()
        .map(EventPackage._fromJson)
        .where((p) => p.eventType == 'all' || p.eventType == eventType)
        .toList();
  }

  factory EventPackage._fromJson(Map json) {
    num asNum(Object? v) => num.tryParse(v?.toString() ?? '') ?? 0;
    final items = json['items'];
    final description = json['description']?.toString().trim() ?? '';
    return EventPackage(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      eventType: json['eventType']?.toString() ?? 'all',
      basePrice: asNum(json['basePrice']),
      includedPersons: asNum(json['includedPersons']).toInt(),
      extraPersonPrice: asNum(json['pricePerPerson']),
      maxPersons: asNum(json['maxPersons']).toInt(),
      items: items is List ? items.map((e) => e.toString()).toList() : const [],
      description: description.isEmpty ? null : description,
    );
  }
}
