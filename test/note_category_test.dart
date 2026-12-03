import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';

void main() {
  group('parseCategory', () {
    test('maps each known label', () {
      expect(parseCategory('work'), NoteCategory.work);
      expect(parseCategory('personal'), NoteCategory.personal);
      expect(parseCategory('idea'), NoteCategory.idea);
      expect(parseCategory('other'), NoteCategory.other);
    });

    test('ignores case, whitespace and punctuation', () {
      expect(parseCategory('  Work. '), NoteCategory.work);
      expect(parseCategory('"IDEA"'), NoteCategory.idea);
      expect(parseCategory('personal\n'), NoteCategory.personal);
    });

    test('finds the label inside a chatty answer', () {
      expect(parseCategory('Category: work'), NoteCategory.work);
      expect(
        parseCategory('I would say this is personal.'),
        NoteCategory.personal,
      );
    });

    test('takes the first known label when several appear', () {
      expect(parseCategory('idea, work'), NoteCategory.idea);
    });

    test('does not match a label inside a longer word', () {
      expect(parseCategory('networking'), NoteCategory.other);
      expect(parseCategory('ideal'), NoteCategory.other);
    });

    test('null, empty and unknown values become other', () {
      expect(parseCategory(null), NoteCategory.other);
      expect(parseCategory(''), NoteCategory.other);
      expect(parseCategory('   '), NoteCategory.other);
      expect(parseCategory('finance'), NoteCategory.other);
      expect(parseCategory('???'), NoteCategory.other);
    });
  });
}
