import '../../../../core/utils/addon_scope_filter.dart';
import '../../data/models/offer_booking_model.dart';

/// Parses API add-on entries (included with offer or selected lines).
List<Map<String, dynamic>> parseOfferAddOnRows(dynamic raw) {
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final item in raw) {
    if (item is Map) {
      out.add(Map<String, dynamic>.from(item));
    }
  }
  return filterAddOnsForScope(out, AddOnScope.offer);
}

/// Lines to show for a booking: explicit selections, else included add-ons from snapshot.
List<Map<String, dynamic>> effectiveBookingAddOnRows(OfferBookingModel b) {
  final selected = parseOfferAddOnRows(b.selectedAddOns);
  if (selected.isNotEmpty) return selected;
  final snap = b.offerSnapshot;
  final fromSnap = parseOfferAddOnRows(snap['includedAddOns']);
  if (fromSnap.isNotEmpty) return fromSnap;
  return parseOfferAddOnRows(snap['included_add_ons']);
}

String offerAddOnLineLabel(Map<String, dynamic> m) {
  final name = (m['name'] ?? m['title'] ?? '').toString().trim();
  final qty = _readQty(m['quantity']);
  if (name.isEmpty) return '—${qty > 0 ? ' × $qty' : ''}';
  return qty > 0 ? '$name × $qty' : name;
}

double offerAddOnLineTotal(Map<String, dynamic> m) {
  final price = _readDouble(m['price']);
  final qty = _readQty(m['quantity']);
  return price * qty;
}

int _readQty(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

double _readDouble(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}
