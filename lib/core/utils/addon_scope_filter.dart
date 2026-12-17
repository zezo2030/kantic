enum AddOnScope {
  hallBooking,
  schoolTrip,
  privateEvent,
  offer,
}

bool addOnMatchesScope(Map<String, dynamic> addOn, AddOnScope scope) {
  final declaredScopes = _declaredScopes(addOn);
  if (declaredScopes.isNotEmpty) {
    return declaredScopes.any((value) => _matchesScopeToken(value, scope));
  }

  final name = _normalizedText(
    [
      addOn['name'],
      addOn['nameAr'],
      addOn['name_ar'],
      addOn['title'],
      addOn['titleAr'],
      addOn['title_ar'],
      addOn['description'],
      addOn['descriptionAr'],
      addOn['description_ar'],
    ].whereType<Object>().join(' '),
  );

  if (_looksLikeSchoolTrip(name)) return scope == AddOnScope.schoolTrip;
  if (_looksLikePrivateEvent(name)) return scope == AddOnScope.privateEvent;
  if (_looksLikeOffer(name)) return scope == AddOnScope.offer;
  if (_looksLikeHallBooking(name)) return scope == AddOnScope.hallBooking;

  // Legacy add-ons were created before scopes existed. Keep those in the
  // regular hall booking bucket instead of leaking them into offers/trips/events.
  return scope == AddOnScope.hallBooking;
}

List<Map<String, dynamic>> filterAddOnsForScope(
  Iterable<Map<String, dynamic>> addOns,
  AddOnScope scope,
) {
  return addOns.where((addOn) => addOnMatchesScope(addOn, scope)).toList();
}

Set<String> _declaredScopes(Map<String, dynamic> addOn) {
  const keys = [
    'scope',
    'scopes',
    'category',
    'categories',
    'type',
    'types',
    'target',
    'targets',
    'context',
    'contexts',
    'module',
    'modules',
    'bookingType',
    'booking_type',
    'appliesTo',
    'applies_to',
    'applicableTo',
    'applicable_to',
    'availableFor',
    'available_for',
  ];

  final values = <String>{};
  for (final key in keys) {
    _collectScopeValues(addOn[key], values);
  }
  return values;
}

void _collectScopeValues(dynamic raw, Set<String> out) {
  if (raw == null) return;
  if (raw is Iterable) {
    for (final value in raw) {
      _collectScopeValues(value, out);
    }
    return;
  }
  if (raw is Map) {
    for (final value in raw.values) {
      _collectScopeValues(value, out);
    }
    return;
  }

  final text = _normalizedText(raw.toString());
  if (text.isNotEmpty) out.add(text);
}

bool _matchesScopeToken(String token, AddOnScope scope) {
  switch (scope) {
    case AddOnScope.hallBooking:
      if (_isGeneralScopeToken(token)) return true;
      return _containsAny(token, const [
        'hall',
        'halls',
        'hall booking',
        'hall_booking',
        'booking',
        'bookings',
        'regular',
        'normal',
        'default addon',
        'default_addon',
        'قاعة',
        'قاعه',
        'قاعات',
        'صالة',
        'صاله',
        'صالات',
        'حجز',
        'حجوزات',
        'حجز قاعة',
        'حجوزات قاعات',
        'ديكور',
        'ديكورات',
        'تزيين',
        'زينة',
        'زينه',
      ]);
    case AddOnScope.privateEvent:
      return _containsAny(token, const [
        'private',
        'private event',
        'private_event',
        'special event',
        'special_event',
        'event',
        'events',
        'party',
        'parties',
        'occasion',
        'occasions',
        'مناسبة',
        'مناسبه',
        'مناسبات',
        'حفلة',
        'حفله',
        'حفلات',
        'حفل',
        'فعالية',
        'فعاليه',
        'فعاليات',
        'خاص',
        'خاصة',
        'خاصه',
        'حفل خاص',
        'حفلة خاصة',
        'حفله خاصه',
        'ديكور',
        'ديكورات',
      ]);
    case AddOnScope.schoolTrip:
      return _containsAny(token, const [
        'trip',
        'trips',
        'school trip',
        'school_trip',
        'school',
        'student',
        'students',
        'رحلة',
        'رحله',
        'رحلات',
        'مدرسة',
        'مدرسه',
        'مدرسي',
        'مدرسية',
        'مدرسيه',
        'طلاب',
        'طالب',
        'طلبة',
        'طلبه',
        'حجز مدرسي',
        'حجوزات مدرسية',
        'حجوزات مدرسيه',
      ]);
    case AddOnScope.offer:
      return _containsAny(token, const [
        'offer',
        'offers',
        'offer product',
        'offer_product',
        'product offer',
        'product',
        'products',
        'deal',
        'deals',
        'عرض',
        'عروض',
        'منتج',
        'منتجات',
        'منتج عرض',
        'منتجات عروض',
        'منتجات العروض',
      ]);
  }
}

bool _looksLikeHallBooking(String text) {
  return _containsAny(text, const [
    'hall',
    'halls',
    'hall booking',
    'hall_booking',
    'booking',
    'bookings',
    'decoration',
    'decorations',
    'decor',
    'hall decor',
    'hall decoration',
    'قاعة',
    'قاعه',
    'قاعات',
    'صالة',
    'صاله',
    'صالات',
    'حجز قاعة',
    'حجوزات قاعات',
    'ديكور',
    'ديكورات',
    'تزيين',
    'زينة',
    'زينه',
  ]);
}

bool _looksLikeSchoolTrip(String text) {
  return _containsAny(text, const [
    'school trip',
    'school_trip',
    'school',
    'student',
    'students',
    'رحلة مدرسية',
    'رحله مدرسيه',
    'رحلات مدرسية',
    'رحلات مدرسيه',
    'مدرسة',
    'مدرسه',
    'مدرسي',
    'مدرسية',
    'مدرسيه',
    'طلاب',
    'طالب',
    'طلبة',
    'طلبه',
    'حجز مدرسي',
    'حجوزات مدرسية',
    'حجوزات مدرسيه',
  ]);
}

bool _looksLikePrivateEvent(String text) {
  return _containsAny(text, const [
    'private event',
    'private_event',
    'special event',
    'special_event',
    'party',
    'parties',
    'occasion',
    'occasions',
    'مناسبة',
    'مناسبه',
    'مناسبات',
    'حفلة',
    'حفله',
    'حفلات',
    'حفل',
    'فعالية',
    'فعاليه',
    'فعاليات',
    'خاص',
    'خاصة',
    'خاصه',
  ]);
}

bool _looksLikeOffer(String text) {
  return _containsAny(text, const [
    'offer',
    'offer product',
    'offer_product',
    'product offer',
    'عرض',
    'عروض',
    'منتج عرض',
    'منتجات عروض',
    'منتجات العروض',
  ]);
}

bool _containsAny(String value, List<String> needles) {
  return needles.any((needle) => value.contains(_normalizedText(needle)));
}

bool _isGeneralScopeToken(String text) {
  return text == 'general' ||
      text == 'default' ||
      text == 'common' ||
      text == 'regular' ||
      text == 'normal' ||
      text == 'عام' ||
      text == 'عامة' ||
      text == 'عامه' ||
      text == 'افتراضي' ||
      text == 'افتراضية' ||
      text == 'افتراضيه';
}

String _normalizedText(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
