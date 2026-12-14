import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../lib/database/app_database.dart';
import '../lib/services/generated_exercise_draft_repository.dart';
import '../lib/services/generated_exercise_proposal_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  test('generated drafts enter the existing library only after both approvals and never duplicate', () async {
    final db = await AppDatabase.instance.database;
    final repository = GeneratedExerciseDraftRepository.instance;

    final originalLibraryCount = sqflite.Sqflite.firstIntValue(
      await db.rawQuery(
        "SELECT COUNT(*) FROM exercise_library WHERE COALESCE(catalog_key, '') NOT LIKE 'WAC-GEN-DRAFT-%'",
      ),
    )!;
    final generatedCountBefore = sqflite.Sqflite.firstIntValue(
      await db.rawQuery(
        "SELECT COUNT(*) FROM exercise_library WHERE catalog_key LIKE 'WAC-GEN-DRAFT-%'",
      ),
    )!;
    final testRun = DateTime.now().microsecondsSinceEpoch;

    Future<Map<String, Object?>> createDraft(String suffix) async {
      final proposal = GeneratedExerciseProposalEngine.generateForMissingSelection(
        category: 'مهارات فنية',
        purpose: 'مهمة تحقق تكاملية $testRun $suffix',
        targetCapacity: 'هدف تحقق تكاملي $testRun $suffix',
        objective: 'اختبار اعتماد المسودة $testRun $suffix',
        ageGroup: 'ناشئين',
        experienceLevel: 'متوسط',
        wrestlingStyle: 'حرة',
        allocatedSeconds: 60,
      );
      expect(proposal.status, 'generated_draft');
      final exercise = Map<String, Object?>.from(proposal.exercise!);
      final draftId = await repository.saveDraft(exercise);
      return {'id': draftId, 'exercise': exercise};
    }

    Future<void> approveScientific(int id) => repository.updateReview(
      id: id,
      reviewType: 'scientific',
      status: 'approved',
      reviewerName: 'مراجع الاختبار',
      rationale: 'اجتازت مراجعة وصف المهمة والملاءمة؛ الجرعة غير مثبتة.',
      sourceTitle: 'مرجع اختبار التكامل',
      sourcePage: 'قسم الملاءمة والسلامة',
    );

    Future<void> approveCoach(int id) => repository.updateReview(
      id: id,
      reviewType: 'coach',
      status: 'approved',
      reviewerName: 'مدرب الاختبار',
      rationale: 'اعتماد وصف المهمة للاستخدام بعد التحقق الفردي.',
    );

    Future<int> generatedCatalogCount() async =>
        sqflite.Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM exercise_library WHERE catalog_key LIKE 'WAC-GEN-DRAFT-%'",
          ),
        )!;

    // Scientific approval alone must not promote a draft.
    final scientificOnly = await createDraft('علمي');
    final scientificOnlyId = scientificOnly['id'] as int;
    await approveScientific(scientificOnlyId);
    expect(await generatedCatalogCount(), generatedCountBefore);
    await expectLater(
      repository.promoteApprovedDraftToLibrary(scientificOnlyId),
      throwsStateError,
    );

    // Coach approval alone must not promote a different draft.
    final coachOnly = await createDraft('مدرب');
    final coachOnlyId = coachOnly['id'] as int;
    await approveCoach(coachOnlyId);
    expect(await generatedCatalogCount(), generatedCountBefore);
    await expectLater(
      repository.promoteApprovedDraftToLibrary(coachOnlyId),
      throwsStateError,
    );

    // Either review order is allowed, but promotion happens only after both.
    final fullyApproved = await createDraft('اعتماد مزدوج');
    final fullyApprovedId = fullyApproved['id'] as int;
    await approveCoach(fullyApprovedId);
    expect(await generatedCatalogCount(), generatedCountBefore);
    await approveScientific(fullyApprovedId);

    final promotedRows = await db.query(
      'generated_exercise_drafts',
      columns: ['catalog_exercise_id', 'promoted_at'],
      where: 'id = ?',
      whereArgs: [fullyApprovedId],
      limit: 1,
    );
    final catalogId = promotedRows.single['catalog_exercise_id'] as int;
    expect(promotedRows.single['promoted_at'], isNotNull);

    final catalogRows = await db.query(
      'exercise_library',
      where: 'id = ?',
      whereArgs: [catalogId],
      limit: 1,
    );
    expect(catalogRows, hasLength(1));
    expect(catalogRows.single['dose_evidence_class'], 'not_established');
    expect(catalogRows.single['recommended_sets'], isNull);
    expect(catalogRows.single['recommended_reps'], isNull);
    expect(catalogRows.single['recommended_work_seconds'], isNull);
    expect(catalogRows.single['recommended_rest_seconds'], isNull);

    // Retrying promotion and repeating the final approval are idempotent.
    expect(
      await repository.promoteApprovedDraftToLibrary(fullyApprovedId),
      catalogId,
    );
    await approveScientific(fullyApprovedId);
    await expectLater(
      repository.updateReview(
        id: fullyApprovedId,
        reviewType: 'coach',
        status: 'rejected',
        reviewerName: 'مدرب الاختبار',
        rationale: 'محاولة سحب الاعتماد بعد الإضافة.',
      ),
      throwsStateError,
    );
    expect(await generatedCatalogCount(), generatedCountBefore + 1);
    final stillApproved = await db.query(
      'exercise_library',
      columns: ['review_status'],
      where: 'id = ?',
      whereArgs: [catalogId],
      limit: 1,
    );
    expect(stillApproved.single['review_status'], 'approved');

    // Saving the same generated request must return its existing draft.
    expect(
      await repository.saveDraft(
        Map<String, Object?>.from(fullyApproved['exercise'] as Map),
      ),
      fullyApprovedId,
    );

    // Existing seeded/library exercises are preserved; only the approved
    // generated draft is added.
    final finalOriginalLibraryCount = sqflite.Sqflite.firstIntValue(
      await db.rawQuery(
        "SELECT COUNT(*) FROM exercise_library WHERE COALESCE(catalog_key, '') NOT LIKE 'WAC-GEN-DRAFT-%'",
      ),
    )!;
    expect(finalOriginalLibraryCount, originalLibraryCount);
    expect(await generatedCatalogCount(), generatedCountBefore + 1);

    final history = await repository.getReviewHistory(fullyApprovedId);
    expect(history.length, 3);
  });
}
