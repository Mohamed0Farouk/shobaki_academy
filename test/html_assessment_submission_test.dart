import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shobaki_academy/model/html_assessment_submission.dart';

void main() {
  Map<String, dynamic> envelope({
    dynamic grade = 75,
    dynamic maxGrade = 100,
    dynamic answers = const {'q1': 'B'},
  }) => {
    'source': 'shobaki_assessment',
    'event': 'submit',
    'payload': {
      'schema_version': htmlAssessmentSchemaVersion,
      'grade': grade,
      'max_grade': maxGrade,
      'answers': answers,
    },
  };

  test('parses valid score and computes percentage', () {
    final submission = HtmlAssessmentSubmission.fromBridgeMessage(
      jsonEncode(envelope(grade: 3, maxGrade: 4)),
    );

    expect(submission.grade, 3);
    expect(submission.maxGrade, 4);
    expect(submission.percentage, 75);
    expect(submission.answers, {'q1': 'B'});
  });

  test('accepts bridge payloads encoded as maps or nested JSON strings', () {
    final message = envelope();
    message['payload'] = jsonEncode(message['payload']);

    expect(HtmlAssessmentSubmission.fromBridgeMessage(message).grade, 75);
  });

  test('stores answer format marker and elapsed time', () {
    final submission = HtmlAssessmentSubmission.fromBridgeMessage(envelope());

    expect(
      submission.toStoredAnswers(durationSeconds: 95),
      containsPair('_format', htmlAssessmentFormat),
    );
    expect(
      submission.toStoredAnswers(durationSeconds: 95),
      containsPair('duration_seconds', 95),
    );
    expect(submission.toStoredAnswers(durationSeconds: 95)['responses'], {
      'q1': 'B',
    });
  });

  test('restores a previously stored result for review mode', () {
    final stored = HtmlAssessmentSubmission.fromBridgeMessage(
      envelope(grade: 4, maxGrade: 5),
    ).toStoredAnswers(durationSeconds: 83);
    final restored = HtmlAssessmentSubmission.fromStoredResult({
      'grade': 4,
      'max_grade': 5,
      'answers': stored,
    });

    expect(restored.grade, 4);
    expect(restored.maxGrade, 5);
    expect(restored.answers, {'q1': 'B'});
    expect(
      restored.toReviewPayload(durationSeconds: 83),
      containsPair('duration_seconds', 83),
    );
  });

  test('rejects invalid score ranges and non-integer grades', () {
    expect(
      () => HtmlAssessmentSubmission.fromBridgeMessage(
        envelope(grade: 101, maxGrade: 100),
      ),
      throwsFormatException,
    );
    expect(
      () => HtmlAssessmentSubmission.fromBridgeMessage(
        envelope(grade: 2.5, maxGrade: 10),
      ),
      throwsFormatException,
    );
    expect(
      () => HtmlAssessmentSubmission.fromBridgeMessage(
        envelope(grade: 0, maxGrade: 0),
      ),
      throwsFormatException,
    );
  });

  test('rejects unsupported bridge versions and malformed answers', () {
    final unsupported = envelope();
    (unsupported['payload'] as Map)['schema_version'] = 2;
    expect(
      () => HtmlAssessmentSubmission.fromBridgeMessage(unsupported),
      throwsFormatException,
    );
    expect(
      () => HtmlAssessmentSubmission.fromBridgeMessage(
        envelope(answers: ['not', 'a', 'map']),
      ),
      throwsFormatException,
    );
    expect(
      () => HtmlAssessmentSubmission.fromBridgeMessage(
        envelope(answers: {1: 'not a string key'}),
      ),
      throwsFormatException,
    );
  });

  test('decodes stored HTML answers from Map or JSON string', () {
    final storedMap = HtmlAssessmentSubmission.fromBridgeMessage(
      envelope(grade: 4, maxGrade: 5),
    ).toStoredAnswers(durationSeconds: 125);

    expect(HtmlAssessmentSubmission.isHtmlAssessmentAnswers(storedMap), isTrue);
    expect(
      HtmlAssessmentSubmission.decodeStoredAnswers(storedMap),
      containsPair('_format', htmlAssessmentFormat),
    );
    expect(HtmlAssessmentSubmission.storedDurationSeconds(storedMap), 125);

    final encoded = jsonEncode(storedMap);
    expect(HtmlAssessmentSubmission.isHtmlAssessmentAnswers(encoded), isTrue);
    expect(HtmlAssessmentSubmission.storedDurationSeconds(encoded), 125);

    final legacyAnswers = {'q-legacy-1': 'A'};
    expect(
      HtmlAssessmentSubmission.isHtmlAssessmentAnswers(legacyAnswers),
      isFalse,
    );
    expect(
      HtmlAssessmentSubmission.decodeStoredAnswers(legacyAnswers),
      isNull,
    );
    expect(HtmlAssessmentSubmission.storedDurationSeconds(legacyAnswers), 0);
  });
}
