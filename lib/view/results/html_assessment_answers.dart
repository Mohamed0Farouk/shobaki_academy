import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shobaki_academy/model/html_assessment_submission.dart';

class HtmlAssessmentAnswersPage extends StatelessWidget {
  const HtmlAssessmentAnswersPage({super.key, required this.result});

  final Map<String, dynamic> result;

  @override
  Widget build(BuildContext context) {
    final title = _assessmentTitle();
    final score = result['grade']?.toString() ?? '—';
    final maxScore = result['max_grade']?.toString() ?? '—';
    final percentage = _percentageLabel();
    final answers = _storedAnswers();
    final responses = answers['responses'];
    final questionResults = answers['question_results'];
    final duration = answers['duration_seconds'];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      '$score / $maxScore',
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      percentage,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (duration is num) ...[
                      const SizedBox(height: 8),
                      Text('المدة: ${_formatDuration(duration.toInt())}'),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'إجاباتك',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (responses is Map && responses.isNotEmpty)
              ...responses.entries.map(
                (entry) => Card(
                  child: ListTile(
                    title: Text(entry.key.toString()),
                    subtitle: Text(_formatValue(entry.value)),
                  ),
                ),
              )
            else
              const ListTile(title: Text('لا توجد إجابات محفوظة')),
            if (questionResults is List && questionResults.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'تفصيل الدرجات',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              ...questionResults.map(
                (question) => Card(
                  child: ListTile(
                    title: Text(_questionTitle(question)),
                    trailing: Text(
                      _questionGrade(question),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _storedAnswers() {
    final stored = HtmlAssessmentSubmission.decodeStoredAnswers(
      result['answers'],
    );
    if (stored != null && stored['responses'] is Map) {
      return stored;
    }
    return const {};
  }

  String _assessmentTitle() {
    final related = result['exam'] ?? result['homework'];
    if (related is Map && related['title'] != null) {
      return related['title'].toString();
    }
    return 'نتيجة التقييم';
  }

  String _percentageLabel() {
    final percentage = result['percentage'];
    if (percentage is num) return '${percentage.toStringAsFixed(1)}%';
    final grade = result['grade'];
    final maxGrade = result['max_grade'];
    if (grade is num && maxGrade is num && maxGrade > 0) {
      return '${(grade * 100 / maxGrade).toStringAsFixed(1)}%';
    }
    return 'النسبة غير متاحة';
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  String _formatValue(dynamic value) {
    if (value is Map || value is List) {
      return const JsonEncoder.withIndent('  ').convert(value);
    }
    return value?.toString() ?? '—';
  }

  String _questionTitle(dynamic question) {
    if (question is Map) {
      return (question['id'] ?? question['question_id'] ?? 'السؤال').toString();
    }
    return question?.toString() ?? 'السؤال';
  }

  String _questionGrade(dynamic question) {
    if (question is Map) {
      final grade = question['grade'];
      final maxGrade = question['max_grade'];
      if (grade != null && maxGrade != null) return '$grade / $maxGrade';
      if (grade != null) return grade.toString();
    }
    return '—';
  }
}
