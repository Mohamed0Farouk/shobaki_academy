import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shobaki_academy/controller/results_controller.dart';
import 'package:shobaki_academy/model/html_assessment_submission.dart';
import 'package:shobaki_academy/view/results/answers.dart';
import 'package:shobaki_academy/view/results/html_assessment_answers.dart';
import 'package:shobaki_academy/view/results/results_page.dart';
import 'package:shobaki_academy/view/sub/html_assessment_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  Map<String, dynamic> htmlExamRow({
    String id = 'res-exam-1',
    String examId = 'exam-1',
    String title = 'امتحان الوحدة الأولى',
    String description = 'اختبار شامل على الجبر',
    String? fileUrl = 'https://cdn.example.com/assessments/exam1.html',
    int grade = 8,
    int maxGrade = 10,
    num percentage = 80,
    int durationSeconds = 125,
    String createdAt = '2026-12-16T10:30:00Z',
  }) {
    return {
      'id': id,
      'exam_id': examId,
      'grade': grade,
      'max_grade': maxGrade,
      'percentage': percentage,
      'created_at': createdAt,
      'answers': {
        '_format': htmlAssessmentFormat,
        'schema_version': htmlAssessmentSchemaVersion,
        'responses': {'q1': 'A'},
        'duration_seconds': durationSeconds,
      },
      'exam': {
        'id': examId,
        'title': title,
        'description': description,
        'exam_file_url': fileUrl,
      },
    };
  }

  Map<String, dynamic> htmlHomeworkRow({
    String id = 'res-hw-1',
    String homeworkId = 'hw-1',
    String title = 'واجب الدرس الثاني',
    String description = 'تمارين المعادلات الخطية',
    String? fileUrl = 'https://cdn.example.com/assessments/hw1.html',
    int grade = 9,
    int maxGrade = 10,
    num percentage = 90,
    int durationSeconds = 65,
    String createdAt = '2026-12-15T14:00:00Z',
  }) {
    return {
      'id': id,
      'homework_id': homeworkId,
      'grade': grade,
      'max_grade': maxGrade,
      'percentage': percentage,
      'created_at': createdAt,
      'answers': {
        '_format': htmlAssessmentFormat,
        'schema_version': htmlAssessmentSchemaVersion,
        'responses': {'q1': 'B'},
        'duration_seconds': durationSeconds,
      },
      'homework': {
        'id': homeworkId,
        'title': title,
        'description': description,
        'homework_file_url': fileUrl,
      },
    };
  }

  Map<String, dynamic> legacyExamRow() {
    return {
      'id': 'legacy-1',
      'exam_id': 'exam-legacy',
      'grade': 4,
      'time': '3:20',
      'created_at': '2026-10-01T08:00:00Z',
      'answers': {'q-old-1': 'A', 'q-old-2': 'C'},
      'exam': {
        'id': 'exam-legacy',
        'title': 'اختبار قديم',
        'description': 'وصف الاختبار القديم',
        'questions_number': 5,
      },
    };
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'test-anon-key',
    );
  });

  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  group('ResultsController.buildResultReviewPage', () {
    test('routes HTML exam with URL to HtmlAssessmentPage in review mode', () {
      final row = htmlExamRow();
      final page = ResultsController.buildResultReviewPage(row, isExam: true);

      expect(page, isA<HtmlAssessmentPage>());
      final htmlPage = page as HtmlAssessmentPage;
      expect(htmlPage.isExam, isTrue);
      expect(htmlPage.id, 'exam-1');
      expect(
        htmlPage.url,
        'https://cdn.example.com/assessments/exam1.html',
      );
      expect(htmlPage.title, 'امتحان الوحدة الأولى');
      expect(htmlPage.initialResult, same(row));
    });

    test('routes HTML homework with URL to HtmlAssessmentPage in review mode', () {
      final row = htmlHomeworkRow();
      final page = ResultsController.buildResultReviewPage(row, isExam: false);

      expect(page, isA<HtmlAssessmentPage>());
      final htmlPage = page as HtmlAssessmentPage;
      expect(htmlPage.isExam, isFalse);
      expect(htmlPage.id, 'hw-1');
      expect(
        htmlPage.url,
        'https://cdn.example.com/assessments/hw1.html',
      );
      expect(htmlPage.title, 'واجب الدرس الثاني');
      expect(htmlPage.initialResult, same(row));
    });

    test('falls back to HtmlAssessmentAnswersPage when HTML URL is missing', () {
      final row = htmlExamRow(fileUrl: '');
      final page = ResultsController.buildResultReviewPage(row, isExam: true);

      expect(page, isA<HtmlAssessmentAnswersPage>());
      expect((page as HtmlAssessmentAnswersPage).result, same(row));
    });

    test('routes legacy question-bank submission to AnswersPage', () {
      final row = legacyExamRow();
      final page = ResultsController.buildResultReviewPage(row, isExam: true);

      expect(page, isA<AnswersPage>());
      expect((page as AnswersPage).answers, {'q-old-1': 'A', 'q-old-2': 'C'});
    });
  });

  group('AssessmentResultSummary and ResultsController state', () {
    test('extracts HTML and legacy metadata accurately', () {
      final htmlRow = htmlExamRow();
      htmlRow['answers'] = jsonEncode(htmlRow['answers']);

      final htmlSummary = AssessmentResultSummary.fromRow(
        htmlRow,
        isExam: true,
      );
      expect(htmlSummary.isHtmlAssessment, isTrue);
      expect(htmlSummary.canReviewInWebView, isTrue);
      expect(htmlSummary.grade, 8);
      expect(htmlSummary.maxGrade, 10);
      expect(htmlSummary.percentage, 80.0);
      expect(htmlSummary.durationLabel, '2:05');
      expect(htmlSummary.dateLabel, isNotNull);

      final legacySummary = AssessmentResultSummary.fromRow(
        legacyExamRow(),
        isExam: true,
      );
      expect(legacySummary.isHtmlAssessment, isFalse);
      expect(legacySummary.canReviewInWebView, isFalse);
      expect(legacySummary.grade, 4);
      expect(legacySummary.maxGrade, 5);
      expect(legacySummary.percentage, 80.0);
      expect(legacySummary.durationLabel, '3:20');
    });

    test('filters exams and homeworks by search query and computes average', () {
      final controller = ResultsController();
      addTearDown(controller.dispose);
      controller.isLoading.value = false;
      controller.exams.assignAll([
        htmlExamRow(
          id: 'e1',
          title: 'اختبار التفاضل',
          percentage: 80,
        ),
        htmlExamRow(
          id: 'e2',
          title: 'اختبار التكامل',
          percentage: 60,
        ),
      ]);
      controller.homeworks.assignAll([
        htmlHomeworkRow(
          id: 'h1',
          title: 'واجب الهندسة',
          percentage: 100,
        ),
      ]);

      expect(controller.totalCount, 3);
      expect(controller.averagePercentage, closeTo(80.0, 0.001));

      controller.updateSearchQuery('التفاضل');
      expect(controller.filteredExams.length, 1);
      expect(controller.filteredHomeworks, isEmpty);

      controller.clearSearch();
      expect(controller.filteredExams.length, 2);
      expect(controller.filteredHomeworks.length, 1);
    });
  });

  group('ResultsPage widget', () {
    ResultsController createSeededController() {
      final controller = ResultsController();
      controller.isLoading.value = false;
      controller.exams.assignAll([htmlExamRow()]);
      controller.homeworks.assignAll([htmlHomeworkRow()]);
      return controller;
    }

    Widget buildApp(ResultsController controller, Size size) {
      return MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          home: ResultsPage(controller: controller, autoLoad: false),
        ),
      );
    }

    testWidgets('renders HTML exam and homework cards cleanly on mobile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = createSeededController();
      await tester.pumpWidget(buildApp(controller, const Size(390, 844)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('امتحان الوحدة الأولى'), findsOneWidget);
      expect(find.text('واجب الدرس الثاني'), findsOneWidget);
      expect(find.text('8 / 10'), findsOneWidget);
      expect(find.text('80.0%'), findsOneWidget);
      expect(find.text('9 / 10'), findsOneWidget);
      expect(find.text('90.0%'), findsOneWidget);
      expect(find.text('2:05'), findsOneWidget);
      expect(find.text('مراجعة الإجابات'), findsNWidgets(2));
    });

    testWidgets(
      'supports live search, clear button, and filter chips on desktop',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = createSeededController();
        await tester.pumpWidget(buildApp(controller, const Size(1280, 800)));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('امتحان الوحدة الأولى'), findsOneWidget);
        expect(find.text('واجب الدرس الثاني'), findsOneWidget);

        // Filter to exams only
        await tester.tap(find.text('الاختبارات (1)'));
        await tester.pumpAndSettle();
        expect(find.text('امتحان الوحدة الأولى'), findsOneWidget);
        expect(find.text('واجب الدرس الثاني'), findsNothing);

        // Back to all
        await tester.tap(find.text('الكل (2)'));
        await tester.pumpAndSettle();
        expect(find.text('واجب الدرس الثاني'), findsOneWidget);

        // Search filters cards live and clear button restores all
        await tester.enterText(find.byType(TextField), 'الدرس الثاني');
        await tester.pumpAndSettle();
        expect(find.text('امتحان الوحدة الأولى'), findsNothing);
        expect(find.text('واجب الدرس الثاني'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('امتحان الوحدة الأولى'), findsOneWidget);
        expect(find.text('واجب الدرس الثاني'), findsOneWidget);
      },
    );
  });
}
