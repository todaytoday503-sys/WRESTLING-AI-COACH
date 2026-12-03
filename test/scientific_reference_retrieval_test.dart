import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/scientific_reference_retrieval.dart';

void main() {
  group('ScientificReferenceRetrieval', () {
    final pages = <Map<String, Object?>>[
      {
        'reference_id': 1, 'page_number': 12,
        'page_text': 'تتطلب تنمية القوة لدى الناشئين مراعاة العمر التدريبي والتدرج في الحمل.',
        'title': 'تدريب الناشئين', 'authors': 'مؤلف يحتاج تحققًا',
        'publication_year': 2020, 'review_status': 'pending_review',
        'topic': 'الإعداد البدني', 'reference_type': 'كتاب',
      },
      {
        'reference_id': 2, 'page_number': 4,
        'page_text': 'مبادئ التحليل الحركي وتقييم الأداء المهاري في المصارعة.',
        'title': 'التحليل الحركي', 'authors': 'باحث',
        'publication_year': 2017, 'review_status': 'approved',
        'topic': 'التحليل الحركي', 'reference_type': 'كتاب',
      },
      {
        'reference_id': 3, 'page_number': 2,
        'page_text': 'Strength development and progressive training load in young athletes.',
        'title': 'Youth conditioning', 'authors': 'Author',
        'publication_year': 2021, 'review_status': 'source_verified',
        'topic': 'strength', 'reference_type': 'book',
      },
    ];

    test('retrieves Arabic matches and preserves page provenance', () {
      final hits = ScientificReferenceRetrieval.search(
        query: 'القوة الناشئين',
        pages: pages,
      );
      expect(hits, isNotEmpty);
      expect(hits.first.referenceId, 1);
      expect(hits.first.pageNumber, 12);
      expect(hits.first.title, 'تدريب الناشئين');
      expect(hits.first.isApprovedEvidence, isFalse);
      expect(hits.first.excerpt, contains('القوة'));
    });

    test('normalizes Arabic alef forms and diacritics', () {
      expect(
        ScientificReferenceRetrieval.search(
          query: 'إعداد القُوَّة',
          pages: [
            {
              ...pages.first,
              'page_text': 'تنمية القوة والإعداد البدني للناشئين',
            },
          ],
        ),
        isNotEmpty,
      );
    });

    test('supports English terms and marks approval separately', () {
      final hits = ScientificReferenceRetrieval.search(
        query: 'strength training',
        pages: pages,
      );
      expect(hits, isNotEmpty);
      expect(hits.first.referenceId, 3);
      expect(hits.first.reviewStatus, 'source_verified');
      expect(hits.first.isApprovedEvidence, isFalse);
    });

    test('returns no results for empty or stop-word-only queries', () {
      expect(ScientificReferenceRetrieval.search(query: '  ', pages: pages), isEmpty);
      expect(ScientificReferenceRetrieval.search(query: 'من في على', pages: pages), isEmpty);
    });

    test('applies result limit', () {
      final hits = ScientificReferenceRetrieval.search(
        query: 'التدريب',
        pages: [pages.first, {...pages.first, 'page_number': 13}],
        limit: 1,
      );
      expect(hits, hasLength(1));
    });
  });
}
