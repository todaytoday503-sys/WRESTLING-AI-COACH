/// Lightweight, page-grounded retrieval over already extracted reference text.
///
/// This is deterministic keyword retrieval, not semantic search or an LLM.
/// Every hit keeps its reference ID, page number and review status so callers
/// can display provenance and avoid treating unreviewed sources as evidence.
class ScientificReferenceHit {
  final int referenceId;
  final int pageNumber;
  final String pageText;
  final String title;
  final String authors;
  final int? publicationYear;
  final String reviewStatus;
  final String topic;
  final String referenceType;
  final int score;
  final String excerpt;

  const ScientificReferenceHit({
    required this.referenceId,
    required this.pageNumber,
    required this.pageText,
    required this.title,
    required this.authors,
    required this.publicationYear,
    required this.reviewStatus,
    required this.topic,
    required this.referenceType,
    required this.score,
    required this.excerpt,
  });

  bool get isApprovedEvidence => reviewStatus == 'approved';

  Map<String, Object?> toMap() => {
    'reference_id': referenceId,
    'page_number': pageNumber,
    'page_text': pageText,
    'title': title,
    'authors': authors,
    'publication_year': publicationYear,
    'review_status': reviewStatus,
    'topic': topic,
    'reference_type': referenceType,
    'score': score,
    'excerpt': excerpt,
    'is_approved_evidence': isApprovedEvidence,
  };
}

class ScientificReferenceRetrieval {
  static final RegExp _tokens = RegExp(r'[\\u0600-\\u06FFa-zA-Z0-9]{2,}');
  static final RegExp _diacritics = RegExp(r'[\\u064B-\\u065F\\u0670]');
  static const Set<String> _stopWords = {
    'من','في','على','الى','إلى','عن','هذا','هذه','ذلك','تلك','مع','ما','هو',
    'هي','ثم','او','أو','the','and','for','with','from','that','this',
  };

  static String normalize(String value) {
    return value
        .replaceAll('ـ', '')
        .replaceAll(_diacritics, '')
        .replaceAll(RegExp(r'[إأآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .toLowerCase();
  }

  static List<String> tokensFor(String value) {
    final normalized = normalize(value);
    return _tokens
        .allMatches(normalized)
        .map((match) => match.group(0)!)
        .where((token) => !_stopWords.contains(token))
        .toSet()
        .toList();
  }

  static List<ScientificReferenceHit> search({
    required String query,
    required List<Map<String, Object?>> pages,
    int limit = 20,
  }) {
    final queryTokens = tokensFor(query);
    if (queryTokens.isEmpty || limit <= 0) return const [];

    final normalizedQuery = normalize(query).trim();
    final hits = <ScientificReferenceHit>[];
    for (final row in pages) {
      final pageText = row['page_text']?.toString() ?? '';
      if (pageText.trim().isEmpty) continue;
      final normalizedText = normalize(pageText);
      final matched = queryTokens.where(normalizedText.contains).toSet();
      if (matched.isEmpty) continue;

      var score = matched.length * 10;
      if (normalizedQuery.length >= 4 &&
          normalizedText.contains(normalizedQuery)) {
        score += 15;
      }
      final status = row['review_status']?.toString() ?? 'pending_review';
      hits.add(ScientificReferenceHit(
        referenceId: (row['reference_id'] as num).toInt(),
        pageNumber: (row['page_number'] as num).toInt(),
        pageText: pageText,
        title: row['title']?.toString() ?? 'مرجع بلا عنوان',
        authors: row['authors']?.toString() ?? 'بيانات المؤلف غير متحققة',
        publicationYear: (row['publication_year'] as num?)?.toInt(),
        reviewStatus: status,
        topic: row['topic']?.toString() ?? '',
        referenceType: row['reference_type']?.toString() ?? '',
        score: score,
        excerpt: _excerpt(pageText, queryTokens),
      ));
    }

    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byTitle = a.title.compareTo(b.title);
      if (byTitle != 0) return byTitle;
      return a.pageNumber.compareTo(b.pageNumber);
    });
    return hits.take(limit).toList(growable: false);
  }

  static String _excerpt(String text, List<String> tokens) {
    final normalized = normalize(text);
    var index = -1;
    for (final token in tokens) {
      index = normalized.indexOf(token);
      if (index >= 0) break;
    }
    if (index < 0) return text.trim().substring(
      0, text.trim().length > 240 ? 240 : text.trim().length);
    final start = (index - 90).clamp(0, text.length).toInt();
    final end = (index + 150).clamp(0, text.length).toInt();
    final prefix = start > 0 ? '…' : '';
    final suffix = end < text.length ? '…' : '';
    return '$prefix${text.substring(start, end).trim()}$suffix';
  }
}
