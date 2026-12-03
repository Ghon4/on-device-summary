/// The small fixed set of categories a note can get.
enum NoteCategory { work, personal, idea, other }

/// Turns whatever the model returned into a [NoteCategory].
///
/// Models add quotes, punctuation or a sentence around the label, so this
/// looks at whole words and takes the first known one. Anything that does
/// not contain a known label becomes [NoteCategory.other].
NoteCategory parseCategory(String? raw) {
  if (raw == null) return NoteCategory.other;
  final words = raw.toLowerCase().split(RegExp(r'[^a-z]+'));
  for (final word in words) {
    for (final category in NoteCategory.values) {
      if (word == category.name) return category;
    }
  }
  return NoteCategory.other;
}
