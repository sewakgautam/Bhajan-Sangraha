class Festival {
  const Festival({
    required this.id,
    required this.nameDevanagari,
    required this.nameEnglish,
    required this.categoryId,
    required this.date,
    this.isObservance = false,
  });

  final String id;
  final String nameDevanagari;
  final String nameEnglish;

  /// Must match a [Category.id] so the app can jump straight to that filter.
  final String categoryId;

  final DateTime date;

  /// A fast or a rite for the dead — एकादशी, पितृ पक्ष — rather than a
  /// celebration. Nobody is wished a happy one, and it is mentioned on the
  /// day only: a fast announced the day after is a fast missed.
  final bool isObservance;

  factory Festival.fromJson(Map<String, dynamic> json) {
    return Festival(
      id: json['id'] as String,
      nameDevanagari: json['name_devanagari'] as String,
      nameEnglish: json['name_english'] as String,
      categoryId: json['category'] as String,
      date: DateTime.parse(json['date'] as String),
      isObservance: json['observance'] == true,
    );
  }
}
