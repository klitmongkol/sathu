// lib/models/prayer_type.dart

enum PrayerType {
  prayer,   // บทสวดทั่วไป
  mantra,   // คาถา
  all,      // ทุกประเภท
}

PrayerType prayerTypeFromString(String? s) {
  if (s == null) return PrayerType.all;
  switch (s.toLowerCase()) {
    case 'prayer':
      return PrayerType.prayer;
    case 'mantra':
      return PrayerType.mantra;
    default:
      return PrayerType.all;
  }
}

String prayerTypeToString(PrayerType t) {
  switch (t) {
    case PrayerType.prayer:
      return 'prayer';
    case PrayerType.mantra:
      return 'mantra';
    case PrayerType.all:
    default:
      return 'all';
  }
}
