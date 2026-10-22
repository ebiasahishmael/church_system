class BibleVerse {
  const BibleVerse({
    required this.reference,
    required this.text,
    this.translation = 'WEB',
  });

  final String reference;
  final String text;
  final String translation;

  String get shareText => '$text\n\n— $reference ($translation)';
}
