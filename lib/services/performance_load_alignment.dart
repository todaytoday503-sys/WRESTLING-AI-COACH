import 'exercise_execution_trend_analyzer.dart';
import 'fuzzy_training_load_engine.dart';

enum PerformanceLoadAlignmentStatus {
  aligned,
  conflicting,
  mixed,
  insufficientData,
  safetyHold,
}

class PerformanceLoadAlignment {
  const PerformanceLoadAlignment({
    required this.status,
    required this.message,
    required this.loadDirection,
    required this.trendDirection,
  });

  final PerformanceLoadAlignmentStatus status;
  final String message;
  final String loadDirection;
  final String trendDirection;

  static PerformanceLoadAlignment analyze({
    required ExerciseExecutionTrendReport trend,
    required FuzzyLoadResult load,
  }) {
    if (load.isSafetyHold) {
      return const PerformanceLoadAlignment(
        status: PerformanceLoadAlignmentStatus.safetyHold,
        message: 'توجد إشارة أمان/ألم أو نقص بيانات يمنع رفع الحمل؛ تُراجع الحالة قبل اعتماد الوحدة التالية.',
        loadDirection: 'مراجعة/إيقاف الزيادة',
        trendDirection: 'لا يُستخدم الاتجاه لتجاوز إشارة الأمان',
      );
    }
    if (trend.metrics.isEmpty) {
      return const PerformanceLoadAlignment(
        status: PerformanceLoadAlignmentStatus.insufficientData,
        message: 'لا توجد قياسات أداء كافية للمقارنة مع توصية الحمل.',
        loadDirection: 'توصية الحمل متاحة',
        trendDirection: 'بيانات الأداء غير كافية',
      );
    }

    final directions = trend.metrics.map((m) => m.direction).toSet();
    if (directions.length > 1) {
      return PerformanceLoadAlignment(
        status: PerformanceLoadAlignmentStatus.mixed,
        message: 'مؤشرات الأداء ليست في اتجاه واحد؛ راجع كل مؤشر وظروف تنفيذ المهمة قبل اتخاذ القرار.',
        loadDirection: _loadDirection(load.recommendation),
        trendDirection: 'مؤشرات متباينة',
      );
    }

    final direction = directions.single;
    final loadDirection = _loadDirection(load.recommendation);
    final aligned =
        (direction == ExecutionTrendDirection.improving && loadDirection == 'زيادة طفيفة') ||
        (direction == ExecutionTrendDirection.declining && loadDirection == 'خفض') ||
        (direction == ExecutionTrendDirection.stable && loadDirection == 'تثبيت');

    final conflicting =
        (direction == ExecutionTrendDirection.improving && loadDirection == 'خفض') ||
        (direction == ExecutionTrendDirection.declining && loadDirection == 'زيادة طفيفة');

    final trendDirection = switch (direction) {
      ExecutionTrendDirection.improving => 'تحسن',
      ExecutionTrendDirection.stable => 'استقرار',
      ExecutionTrendDirection.declining => 'تراجع',
    };

    if (aligned) {
      return PerformanceLoadAlignment(
        status: PerformanceLoadAlignmentStatus.aligned,
        message: 'اتجاه المؤشرات متسق مبدئيًا مع توصية الحمل؛ يظل القرار للمدرب بعد مراجعة السياق.',
        loadDirection: loadDirection,
        trendDirection: trendDirection,
      );
    }
    if (conflicting) {
      return PerformanceLoadAlignment(
        status: PerformanceLoadAlignmentStatus.conflicting,
        message: 'يوجد تعارض بين اتجاه الأداء وتوصية الحمل؛ لا تُطبق الزيادة أو الخفض اعتمادًا على هذه المقارنة وحدها. راجع التعب والاستشفاء والألم وظروف المهمة.',
        loadDirection: loadDirection,
        trendDirection: trendDirection,
      );
    }
    return PerformanceLoadAlignment(
      status: PerformanceLoadAlignmentStatus.mixed,
      message: 'المؤشرات لا تقدم توافقًا واضحًا؛ اعرض البيانات على المدرب وراجع سياق التنفيذ قبل اعتماد الحمل.',
      loadDirection: loadDirection,
      trendDirection: trendDirection,
    );
  }

  static String _loadDirection(LoadRecommendation recommendation) =>
      switch (recommendation) {
        LoadRecommendation.reduceGreatly || LoadRecommendation.reduce => 'خفض',
        LoadRecommendation.maintain => 'تثبيت',
        LoadRecommendation.increaseSlightly => 'زيادة طفيفة',
      };
}
