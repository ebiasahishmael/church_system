class BibleVerse {
  const BibleVerse({
    required this.reference,
    required this.text,
    this.translation = 'NLT',
    this.attribution = nltAttribution,
  });

  static const nltAttribution =
      'Holy Bible, New Living Translation © 1996, 2004, 2015 '
      'Tyndale House Ministries. Used by permission. All rights reserved.';

  final String reference;
  final String text;
  final String translation;
  final String attribution;

  String get shareText =>
      '$text\n\n— $reference ($translation)\n\n$attribution';
}
