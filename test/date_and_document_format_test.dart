import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/utils/document_kind.dart';

void main() {
  test('dates display in US month/day/year format', () {
    final date = DateTime(2026, 12, 3, 15, 45);
    expect(formatDate(date), '12/03/2026');
    expect(formatDateTime(date), '12/03/2026 3:45 PM');
    expect(formatShortDate(date), 'Dec 3');
    expect(formatMonthDay(date), '12/3');
    expect(formatDate(date.toIso8601String()), '12/03/2026');
  });

  test('missing or invalid dates use the fallback', () {
    expect(formatDate(null), '—');
    expect(formatDate(''), '—');
    expect(formatDate('not a date', fallback: 'N/A'), 'N/A');
  });

  test('document kind comes from the file name or Cloudinary link', () {
    expect(documentKindOf('notes.PDF'), DocumentKind.pdf);
    expect(
      documentKindOf('https://res.cloudinary.com/x/image/upload/v1/a.png'),
      DocumentKind.image,
    );
    expect(
      documentKindOf(
        'https://api.cloudinary.com/v1_1/x/raw/download?public_id=lesson/plan.docx&signature=s',
      ),
      DocumentKind.word,
    );
    expect(documentKindOf('https://example.com/file'), DocumentKind.other);
    expect(
      documentUploadExtensions,
      containsAll(['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx']),
    );
  });
}
