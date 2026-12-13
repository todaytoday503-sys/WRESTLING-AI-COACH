/// Descriptive longitudinal trends for the same catalog exercise and task type.
/// This is a coach-facing observation, not a validated performance test or dose rule.
enum ExecutionTrendDirection { improving, stable, declining }

class ExecutionMetricTrend {
  const ExecutionMetricTrend({required this.label, required this.direction, required this.samples, required this.firstValue, required this.latestValue, required this.change, required this.summary});
  final String label;
  final ExecutionTrendDirection direction;
  final int samples;
  final double firstValue;
  final double latestValue;
  final double change;
  final String summary;
}

class ExerciseExecutionTrendReport {
  const ExerciseExecutionTrendReport({required this.taskType, required this.sampleCount, required this.metrics, required this.hasEnoughData});
  final String? taskType;
  final int sampleCount;
  final List<ExecutionMetricTrend> metrics;
  final bool hasEnoughData;
}

class ExerciseExecutionTrendAnalyzer {
  const ExerciseExecutionTrendAnalyzer();
  static double? _number(Object? value) {
    if (value is num) { final n = value.toDouble(); return n.isFinite ? n : null; }
    if (value == null) return null;
    final n = double.tryParse(value.toString());
    return n != null && n.isFinite ? n : null;
  }
  static DateTime _dateOf(Map<String, Object?> row) => DateTime.tryParse(row['recorded_at']?.toString() ?? row['session_date']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);

  ExerciseExecutionTrendReport analyze(List<Map<String, Object?>> records) {
    if (records.isEmpty) return const ExerciseExecutionTrendReport(taskType: null, sampleCount: 0, metrics: [], hasEnoughData: false);
    final sorted = records.toList()..sort((a,b) => _dateOf(a).compareTo(_dateOf(b)));
    final taskType = sorted.last['task_type']?.toString();
    final rows = sorted.where((r) => r['task_type']?.toString() == taskType).toList(growable: false);
    final definitions = <({String label, double threshold, bool lowerIsBetter, double? Function(Map<String,Object?>) read, String unit, bool percentage})>[
      (label:'جودة الأداء', threshold:0.5, lowerIsBetter:false, read:(r)=>_number(r['quality_score']), unit:'درجة', percentage:false),
      (label:'نسبة نجاح المحاولات', threshold:0.05, lowerIsBetter:false, read:(r){ final d=_number(r['attempts_completed']); final n=_number(r['successful_attempts']); if(d==null||n==null||d<=0||n<0||n>d)return null; return n/d; }, unit:'نقطة مئوية', percentage:true),
      (label:'نسبة القرارات المناسبة', threshold:0.05, lowerIsBetter:false, read:(r){ final d=_number(r['decision_opportunities']); final n=_number(r['appropriate_decisions']); if(d==null||n==null||d<=0||n<0||n>d)return null; return n/d; }, unit:'نقطة مئوية', percentage:true),
      (label:'زمن الاستجابة', threshold:0.05, lowerIsBetter:true, read:(r){ final n=_number(r['response_latency_ms']); return n!=null&&n>=0?n:null; }, unit:'مللي ثانية', percentage:false),
    ];
    final trends=<ExecutionMetricTrend>[];
    for(final d in definitions){
      final values=rows.map(d.read).whereType<double>().toList(growable:false);
      if(values.length<3) continue;
      final first=values.first, latest=values.last, delta=latest-first;
      final normalized=first==0?delta.abs():delta.abs()/first.abs();
      final meets=d.label=='جودة الأداء'||d.percentage ? delta.abs()>=d.threshold : normalized>=d.threshold;
      final improved=d.lowerIsBetter?delta<0:delta>0;
      final direction=!meets?ExecutionTrendDirection.stable:improved?ExecutionTrendDirection.improving:ExecutionTrendDirection.declining;
      final shownDelta=d.percentage?delta*100:delta;
      final firstText=d.percentage?(first*100).toStringAsFixed(1):first.toStringAsFixed(1);
      final latestText=d.percentage?(latest*100).toStringAsFixed(1):latest.toStringAsFixed(1);
      final directionText=switch(direction){ExecutionTrendDirection.improving=>'تحسن وصفي',ExecutionTrendDirection.stable=>'مستقر نسبيًا',ExecutionTrendDirection.declining=>'تراجع وصفي'};
      final sign=shownDelta>0?'+':'';
      trends.add(ExecutionMetricTrend(label:d.label,direction:direction,samples:values.length,firstValue:first,latestValue:latest,change:shownDelta,summary:'$directionText • $firstText إلى $latestText ($sign${shownDelta.toStringAsFixed(1)} ${d.unit})'));
    }
    return ExerciseExecutionTrendReport(taskType:taskType,sampleCount:rows.length,metrics:List.unmodifiable(trends),hasEnoughData:rows.length>=3);
  }
}