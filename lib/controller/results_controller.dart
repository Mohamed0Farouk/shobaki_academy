import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' as intl;
import 'package:shobaki_academy/model/html_assessment_submission.dart';
import 'package:shobaki_academy/services/api.dart';
import 'package:shobaki_academy/services/locale_db.dart';
import 'package:shobaki_academy/services/statics.dart';
import 'package:shobaki_academy/utils/text_utils.dart';
import 'package:shobaki_academy/view/results/answers.dart';
import 'package:shobaki_academy/view/results/html_assessment_answers.dart';
import 'package:shobaki_academy/view/sub/html_assessment_page.dart';

enum ResultsFilter { all, exams, homeworks }

/// Normalized presentation and routing metadata for a solved exam or homework row.
class AssessmentResultSummary {
  const AssessmentResultSummary({
    required this.isExam,
    required this.assessmentId,
    required this.title,
    required this.description,
    required this.htmlUrl,
    required this.isHtmlAssessment,
    required this.grade,
    required this.maxGrade,
    required this.percentage,
    required this.durationLabel,
    required this.dateLabel,
  });

  final bool isExam;
  final String assessmentId;
  final String title;
  final String description;
  final String htmlUrl;
  final bool isHtmlAssessment;
  final int? grade;
  final int? maxGrade;
  final double? percentage;
  final String? durationLabel;
  final String? dateLabel;

  bool get canReviewInWebView => isHtmlAssessment && htmlUrl.isNotEmpty;

  factory AssessmentResultSummary.fromRow(
    Map<String, dynamic> item, {
    required bool isExam,
  }) {
    final relationKey = isExam ? 'exam' : 'homework';
    final foreignKey = isExam ? 'exam_id' : 'homework_id';
    final urlKey = isExam ? 'exam_file_url' : 'homework_file_url';

    final related = item[relationKey] is Map
        ? Map<String, dynamic>.from(item[relationKey] as Map)
        : const <String, dynamic>{};

    final rawTitle = related['title']?.toString().trim() ?? '';
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (isExam ? 'الاختبار' : 'الواجب');

    final description = plainTextFromContent(
      related['description']?.toString() ?? '',
    ).trim();

    final assessmentId = (item[foreignKey] ?? related['id'] ?? '').toString();
    final htmlUrl = (related[urlKey] ?? '').toString().trim();
    final isHtmlAssessment = HtmlAssessmentSubmission.isHtmlAssessmentAnswers(
      item['answers'],
    );

    final grade = _asInt(item['grade']);
    final maxGrade = _asInt(item['max_grade']) ?? _legacyMaxGrade(related);
    final percentage = _resolvePercentage(
      item['percentage'],
      grade: grade,
      maxGrade: maxGrade,
    );

    final durationSeconds = HtmlAssessmentSubmission.storedDurationSeconds(
      item['answers'],
    );
    String? durationLabel;
    if (isHtmlAssessment && durationSeconds > 0) {
      durationLabel = _formatDuration(durationSeconds);
    } else {
      final rawTime = item['time']?.toString().trim() ?? '';
      if (rawTime.isNotEmpty) {
        durationLabel = rawTime;
      }
    }

    String? dateLabel;
    final createdAt = item['created_at']?.toString();
    if (createdAt != null && createdAt.isNotEmpty) {
      final parsed = DateTime.tryParse(createdAt);
      if (parsed != null) {
        dateLabel = intl.DateFormat('yyyy/MM/dd').format(parsed.toLocal());
      }
    }

    return AssessmentResultSummary(
      isExam: isExam,
      assessmentId: assessmentId,
      title: title,
      description: description,
      htmlUrl: htmlUrl,
      isHtmlAssessment: isHtmlAssessment,
      grade: grade,
      maxGrade: maxGrade,
      percentage: percentage,
      durationLabel: durationLabel,
      dateLabel: dateLabel,
    );
  }

  static int? _asInt(dynamic value) {
    if (value is num && value.isFinite) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static int? _legacyMaxGrade(Map<String, dynamic> related) {
    final count = _asInt(related['questions_number']);
    if (count != null && count > 0) return count;
    final questions = related['questions'];
    if (questions is List && questions.isNotEmpty) return questions.length;
    return null;
  }

  static double? _resolvePercentage(
    dynamic rawPercentage, {
    required int? grade,
    required int? maxGrade,
  }) {
    if (rawPercentage is num && rawPercentage.isFinite) {
      return rawPercentage.toDouble();
    }
    final parsed = double.tryParse(rawPercentage?.toString() ?? '');
    if (parsed != null && parsed.isFinite) {
      return parsed;
    }
    if (grade != null && maxGrade != null && maxGrade > 0) {
      return grade * 100 / maxGrade;
    }
    return null;
  }

  static String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }
}

class ResultsController extends GetxController {
  ResultsController({this.userStageArg, this.api});

  ApiClient? api;
  final String? userStageArg;

  final TextEditingController searchController = TextEditingController();
  final RxList<Map<String, dynamic>> exams = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> homeworks = <Map<String, dynamic>>[].obs;
  final RxString searchQuery = ''.obs;
  final Rx<ResultsFilter> activeFilter = ResultsFilter.all.obs;
  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  int get totalCount => exams.length + homeworks.length;

  List<Map<String, dynamic>> get filteredExams =>
      _filterRows(exams, isExam: true);

  List<Map<String, dynamic>> get filteredHomeworks =>
      _filterRows(homeworks, isExam: false);

  double? get averagePercentage {
    var sum = 0.0;
    var count = 0;

    void accumulate(List<Map<String, dynamic>> rows, bool isExam) {
      for (final row in rows) {
        final pct = AssessmentResultSummary.fromRow(
          row,
          isExam: isExam,
        ).percentage;
        if (pct != null && pct.isFinite) {
          sum += pct;
          count++;
        }
      }
    }

    accumulate(exams, true);
    accumulate(homeworks, false);
    return count == 0 ? null : sum / count;
  }

  void updateSearchQuery(String value) {
    searchQuery.value = value;
  }

  void clearSearch() {
    searchController.clear();
    searchQuery.value = '';
  }

  void setFilter(ResultsFilter filter) {
    activeFilter.value = filter;
  }

  /// Fetches solved exams and homeworks for the signed-in student.
  Future<void> loadResults({bool forceRefresh = false}) async {
    final studentId = _readStudentId();
    if (studentId == null) {
      exams.clear();
      homeworks.clear();
      errorMessage.value = '';
      isLoading.value = false;
      return;
    }

    if (forceRefresh || (exams.isEmpty && homeworks.isEmpty)) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final client = api ??= ApiClient();
      final responses = await Future.wait([
        client.fetchWithConditions(
          'students_solved_exams',
          filters: {'student_id': studentId},
          orderBy: 'created_at',
          ascending: false,
          select: '*, exam:exams(*)',
        ),
        client.fetchWithConditions(
          'students_solved_homeworks',
          filters: {'student_id': studentId},
          orderBy: 'created_at',
          ascending: false,
          select: '*, homework:homeworks(*)',
        ),
      ]);

      exams.assignAll(
        responses[0].map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
      homeworks.assignAll(
        responses[1].map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
    } catch (e) {
      projectLogger.e('Error loading results: $e');
      errorMessage.value = 'تعذر تحميل النتائج. تحقق من اتصالك وحاول مجددًا.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Opens the appropriate review page for a solved exam or homework row.
  void onSelectResult(Map<String, dynamic> item, {required bool isExam}) {
    Get.to(
      () => buildResultReviewPage(item, isExam: isExam),
      transition: Transition.leftToRightWithFade,
      duration: const Duration(milliseconds: 350),
    );
  }

  /// Builds the review destination widget for either an HTML or legacy assessment.
  static Widget buildResultReviewPage(
    Map<String, dynamic> item, {
    required bool isExam,
  }) {
    final summary = AssessmentResultSummary.fromRow(item, isExam: isExam);
    if (summary.canReviewInWebView) {
      return HtmlAssessmentPage(
        id: summary.assessmentId,
        topicId: '',
        title: summary.title,
        url: summary.htmlUrl,
        isExam: isExam,
        initialResult: item,
      );
    }

    if (summary.isHtmlAssessment) {
      return HtmlAssessmentAnswersPage(result: item);
    }

    return AnswersPage(answers: _decodeLegacyAnswers(item['answers']));
  }

  List<Map<String, dynamic>> _filterRows(
    List<Map<String, dynamic>> rows, {
    required bool isExam,
  }) {
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isEmpty) return rows;

    return rows.where((item) {
      final summary = AssessmentResultSummary.fromRow(item, isExam: isExam);
      return summary.title.toLowerCase().contains(query) ||
          summary.description.toLowerCase().contains(query);
    }).toList();
  }

  String? _readStudentId() {
    if (!Get.isRegistered<LocalDB>()) return null;
    final jsonUserData = Get.find<LocalDB>().sharedPref?.getString('UserData');
    if (jsonUserData == null || jsonUserData.isEmpty) return null;
    try {
      final decoded = jsonDecode(jsonUserData);
      if (decoded is Map && decoded['id'] != null) {
        final id = decoded['id'].toString().trim();
        return id.isEmpty ? null : id;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static Map<String, dynamic> _decodeLegacyAnswers(dynamic raw) {
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } on FormatException {
        return const {};
      }
    }
    return const {};
  }
}
