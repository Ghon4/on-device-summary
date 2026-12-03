import 'note_category.dart';

/// A summary of the input text and the category it was filed under.
class SummaryResult {
  const SummaryResult({required this.summary, required this.category});

  final String summary;
  final NoteCategory category;
}
