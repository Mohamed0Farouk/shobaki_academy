import 'dart:convert';

const String htmlAssessmentFormat = 'shobaki_html_assessment_v1';
const int htmlAssessmentSchemaVersion = 1;

class HtmlAssessmentSubmission {
  const HtmlAssessmentSubmission({
    required this.grade,
    required this.maxGrade,
    required this.answers,
    this.questionResults,
  });

  final int grade;
  final int maxGrade;
  final Map<String, dynamic> answers;
  final List<dynamic>? questionResults;

  double get percentage => grade * 100 / maxGrade;

  factory HtmlAssessmentSubmission.fromBridgeMessage(dynamic raw) {
    final envelope = _decodeJson(raw);
    if (envelope is! Map) {
      throw const FormatException('Submission message must be an object');
    }

    if (envelope['source'] != 'shobaki_assessment' ||
        envelope['event'] != 'submit') {
      throw const FormatException('Unsupported assessment bridge message');
    }

    final payload = _decodeJson(envelope['payload']);
    if (payload is! Map ||
        payload['schema_version'] != htmlAssessmentSchemaVersion) {
      throw const FormatException('Unsupported assessment payload version');
    }

    final answers = payload['answers'];
    if (answers is! Map) {
      throw const FormatException('Submission answers must be an object');
    }
    if (answers.keys.any((key) => key is! String)) {
      throw const FormatException('Submission answer keys must be strings');
    }

    final grade = _readInteger(payload['grade'], 'grade');
    final maxGrade = _readInteger(payload['max_grade'], 'max_grade');
    if (maxGrade <= 0 || grade < 0 || grade > maxGrade) {
      throw const FormatException('Submission score is out of range');
    }

    final questionResults = payload['question_results'];
    if (questionResults != null && questionResults is! List) {
      throw const FormatException('Question results must be a list');
    }

    return HtmlAssessmentSubmission(
      grade: grade,
      maxGrade: maxGrade,
      answers: Map<String, dynamic>.from(answers),
      questionResults: questionResults as List<dynamic>?,
    );
  }

  factory HtmlAssessmentSubmission.fromStoredResult(
    Map<String, dynamic> result,
  ) {
    final storedAnswers = _decodeJson(result['answers']);
    if (storedAnswers is! Map ||
        storedAnswers['_format'] != htmlAssessmentFormat) {
      throw const FormatException('Stored result is not an HTML assessment');
    }

    return HtmlAssessmentSubmission.fromBridgeMessage({
      'source': 'shobaki_assessment',
      'event': 'submit',
      'payload': {
        'schema_version': storedAnswers['schema_version'],
        'grade': result['grade'],
        'max_grade': result['max_grade'],
        'answers': storedAnswers['responses'],
        if (storedAnswers.containsKey('question_results'))
          'question_results': storedAnswers['question_results'],
      },
    });
  }

  Map<String, dynamic> toStoredAnswers({required int durationSeconds}) => {
    '_format': htmlAssessmentFormat,
    'schema_version': htmlAssessmentSchemaVersion,
    'responses': answers,
    if (questionResults != null) 'question_results': questionResults,
    'duration_seconds': durationSeconds,
  };

  Map<String, dynamic> toReviewPayload({required int durationSeconds}) => {
    'schema_version': htmlAssessmentSchemaVersion,
    'grade': grade,
    'max_grade': maxGrade,
    'percentage': percentage,
    'answers': answers,
    if (questionResults != null) 'question_results': questionResults,
    'duration_seconds': durationSeconds,
  };

  /// Decodes stored `answers` JSON/map if it uses the HTML assessment envelope.
  static Map<String, dynamic>? decodeStoredAnswers(dynamic raw) {
    final decoded = _decodeJson(raw);
    if (decoded is Map && decoded['_format'] == htmlAssessmentFormat) {
      return Map<String, dynamic>.from(decoded);
    }
    return null;
  }

  /// Returns whether [raw] is a stored HTML assessment submission envelope.
  static bool isHtmlAssessmentAnswers(dynamic raw) =>
      decodeStoredAnswers(raw) != null;

  /// Extracts non-negative elapsed duration in seconds from stored [raw] answers.
  static int storedDurationSeconds(dynamic raw) {
    final duration = decodeStoredAnswers(raw)?['duration_seconds'];
    if (duration is num && duration.isFinite && duration >= 0) {
      return duration.toInt();
    }
    return 0;
  }
}

dynamic _decodeJson(dynamic value) {
  var decoded = value;
  for (var attempt = 0; attempt < 2 && decoded is String; attempt++) {
    try {
      decoded = jsonDecode(decoded);
    } on FormatException {
      break;
    }
  }
  return decoded;
}

int _readInteger(dynamic value, String fieldName) {
  if (value is! num || !value.isFinite || value % 1 != 0) {
    throw FormatException('$fieldName must be an integer');
  }
  return value.toInt();
}
