import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shobaki_academy/model/html_assessment_submission.dart';
import 'package:shobaki_academy/services/api.dart';
import 'package:shobaki_academy/services/locale_db.dart';
import 'package:shobaki_academy/services/statics.dart';
import 'package:shobaki_academy/view/sub/html_assessment_webview.dart';

class HtmlAssessmentPage extends StatefulWidget {
  const HtmlAssessmentPage({
    super.key,
    required this.id,
    required this.topicId,
    required this.title,
    required this.url,
    required this.isExam,
    this.initialResult,
  });

  final String id;
  final String topicId;
  final String title;
  final String url;
  final bool isExam;
  final Map<String, dynamic>? initialResult;

  @override
  State<HtmlAssessmentPage> createState() => _HtmlAssessmentPageState();
}

class _HtmlAssessmentPageState extends State<HtmlAssessmentPage> {
  final ApiClient _api = ApiClient();
  final DateTime _startedAt = DateTime.now();
  String? _studentId;
  String? _errorMessage;
  Map<String, dynamic>? _savedReviewPayload;
  HtmlAssessmentSubmission? _submittedScore;
  bool _isCheckingAttempt = true;
  bool _isSaving = false;
  bool _canRetryAttemptCheck = true;
  int _returnCountdown = 5;
  Timer? _returnTimer;

  String get _resultsTable =>
      widget.isExam ? 'students_solved_exams' : 'students_solved_homeworks';

  String get _assessmentForeignKey => widget.isExam ? 'exam_id' : 'homework_id';

  @override
  void initState() {
    super.initState();
    if (widget.initialResult != null) {
      _loadInitialResult(widget.initialResult!);
    } else {
      _checkExistingAttempt();
    }
  }

  void _loadInitialResult(Map<String, dynamic> result) {
    try {
      final submission = HtmlAssessmentSubmission.fromStoredResult(result);
      _savedReviewPayload = submission.toReviewPayload(
        durationSeconds: HtmlAssessmentSubmission.storedDurationSeconds(
          result['answers'],
        ),
      );
    } on FormatException catch (error) {
      projectLogger.e('Saved assessment result cannot be restored: $error');
      _errorMessage =
          'سبق تسليم هذا التقييم، لكن تعذر استعادة الإجابات المحفوظة.';
      _canRetryAttemptCheck = false;
    }
    _isCheckingAttempt = false;
  }

  Future<void> _checkExistingAttempt() async {
    try {
      final localDb = Get.find<LocalDB>().sharedPref;
      final userJson = localDb?.getString('UserData');
      if (userJson == null) {
        throw StateError('Student session is missing');
      }

      final userData = jsonDecode(userJson);
      if (userData is! Map || userData['id'] == null) {
        throw StateError('Student ID is missing');
      }
      _studentId = userData['id'].toString();

      final attempts = await _api.fetchWithConditions(
        _resultsTable,
        filters: {
          'student_id': _studentId,
          _assessmentForeignKey: widget.id,
        },
      );
      if (attempts.isNotEmpty) {
        final result = Map<String, dynamic>.from(attempts.first as Map);
        try {
          final submission = HtmlAssessmentSubmission.fromStoredResult(result);
          _savedReviewPayload = submission.toReviewPayload(
            durationSeconds: HtmlAssessmentSubmission.storedDurationSeconds(
              result['answers'],
            ),
          );
        } on FormatException catch (error) {
          projectLogger.e('Saved assessment result cannot be restored: $error');
          _errorMessage =
              'سبق تسليم هذا التقييم، لكن تعذر استعادة الإجابات المحفوظة.';
          _canRetryAttemptCheck = false;
        }
      }
      if (!mounted) return;
      setState(() {
        _isCheckingAttempt = false;
      });
    } catch (error, stackTrace) {
      projectLogger.e('Assessment attempt check failed: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'تعذر التحقق من حالة الاختبار. تحقق من اتصالك وحاول مجددًا.';
        _isCheckingAttempt = false;
        _canRetryAttemptCheck = true;
      });
    }
  }

  Future<void> _handleSubmission(dynamic message) async {
    if (_isSaving || _savedReviewPayload != null || _submittedScore != null) {
      return;
    }

    late final HtmlAssessmentSubmission submission;
    try {
      submission = HtmlAssessmentSubmission.fromBridgeMessage(message);
    } on FormatException catch (error) {
      projectLogger.w('Invalid HTML assessment submission: $error');
      showSnackbar(
        'تعذر حفظ النتيجة',
        'بيانات التسليم غير مكتملة أو غير صالحة.',
        backgroundColor: Colors.red,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final durationSeconds = DateTime.now()
          .difference(_startedAt)
          .inSeconds
          .clamp(0, 7 * 24 * 60 * 60)
          .toInt();
      final result = <String, dynamic>{
        'student_id': _studentId,
        _assessmentForeignKey: widget.id,
        'grade': submission.grade,
        'max_grade': submission.maxGrade,
        'percentage': submission.percentage,
        'answers': submission.toStoredAnswers(
          durationSeconds: durationSeconds,
        ),
      };
      if (widget.isExam) {
        result['time'] = _formatDuration(durationSeconds);
      }

      await _api.insertData(_resultsTable, result);
      if (!mounted) return;
      setState(() {
        _submittedScore = submission;
        _isSaving = false;
        _returnCountdown = 5;
      });
      _startReturnCountdown();
    } catch (error, stackTrace) {
      projectLogger.e('Assessment result save failed: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => _isSaving = false);
      showSnackbar(
        'تعذر حفظ النتيجة',
        'حدث خطأ أثناء حفظ إجابتك. أعد المحاولة عند استقرار الاتصال.',
        backgroundColor: Colors.red,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  void _startReturnCountdown() {
    _returnTimer?.cancel();
    _returnTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_returnCountdown <= 1) {
        timer.cancel();
        Get.back(result: true);
        return;
      }
      setState(() => _returnCountdown--);
    });
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  void _retryAttemptCheck() {
    setState(() {
      _errorMessage = null;
      _isCheckingAttempt = true;
      _canRetryAttemptCheck = true;
    });
    _checkExistingAttempt();
  }

  @override
  void dispose() {
    _returnTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          centerTitle: true,
          actions: [
            if (_savedReviewPayload != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('الدرجة: '),
                      Text(
                        '${_savedReviewPayload!['grade']}/${_savedReviewPayload!['max_grade']}',
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isCheckingAttempt) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _canRetryAttemptCheck
                    ? _retryAttemptCheck
                    : () => Get.back(),
                child: Text(
                  _canRetryAttemptCheck ? 'إعادة المحاولة' : 'العودة',
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_submittedScore != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.task_alt_rounded, size: 48),
              const SizedBox(height: 16),
              Text(
                'درجتك: ${_submittedScore!.grade} / ${_submittedScore!.maxGrade}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                '${_submittedScore!.percentage.toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                'ستعود إلى المحاضرة خلال $_returnCountdown ثوانٍ',
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: HtmlAssessmentWebView(
            url: widget.url,
            savedSubmission: _savedReviewPayload,
            onMessage: _handleSubmission,
            onError: (message) {
              if (!mounted) return;
              showSnackbar(
                'تعذر فتح التقييم',
                message,
                backgroundColor: Colors.red,
                snackPosition: SnackPosition.BOTTOM,
              );
            },
          ),
        ),
        if (_isSaving)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66000000),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }
}
