# HTML assessment contract

The app loads one online HTML file for each exam or homework. The document may
use its own HTML, CSS, and JavaScript for questions, timing, and local scoring.
Do not put Supabase credentials in the document or call Supabase directly from
it.

## Submission bridge

The app injects `window.ShobakiAssessment.submit(payload)`. Call it once after
the student confirms submission:

```js
window.ShobakiAssessment.submit({
  schema_version: 1,
  grade: 76,
  max_grade: 100,
  answers: {
    q1: "A",
    q2: { x: "3", y: "-2" }
  },
  question_results: [
    { id: "q1", grade: 3, max_grade: 3 }
  ]
});
```

`grade` and `max_grade` must be whole numbers and `max_grade` must be positive.
`answers` must be an object keyed by stable question IDs. `question_results` is
optional and may hold the per-question score breakdown. The app calculates the
percentage from the two score totals and records elapsed time. It stores the
responses in the result row's `answers` JSONB column using this envelope:

```json
{
  "_format": "shobaki_html_assessment_v1",
  "schema_version": 1,
  "responses": { "q1": "A" },
  "duration_seconds": 95
}
```

Optional `question_results` are stored in the same envelope. The app writes
`student_id`, the matching `exam_id` or `homework_id`, `grade`, `max_grade`,
`percentage`, and marked answers to the corresponding solved-results table.
Exam elapsed time is also written in `MM:SS` format.

The bridge sends an envelope over the platform-specific host channel. It
supports Android/iOS, Windows WebView2, and the app's macOS WebView. HTML files
must call the bridge after the page is loaded and prevent repeated submission
in their own UI. After a successful save, the app displays the score for five
seconds and returns to the topic.

## Saved-result review

When a student opens a completed HTML assessment, the app loads the same HTML
file in read-only review mode. It provides
`window.ShobakiAssessment.savedSubmission` with the stored score, percentage,
answers, optional question results, and elapsed seconds; sets
`window.ShobakiAssessment.reviewMode` to `true`; then dispatches
`shobaki-assessment-restore` with that saved submission as `event.detail`.

The HTML must listen for this event, restore answers using their stable
question IDs, display the saved score, and disable answer editing and
submission. It must not call `submit` in review mode. The event is dispatched
after the document loads, so the restore listener should be registered by the
HTML itself and remain available after page load. Example:

```js
function restoreAssessment(submission) {
  if (!submission) return;
  // Restore answers and show the saved score; disable all answer controls.
}

window.addEventListener("shobaki-assessment-restore", function (event) {
  restoreAssessment(event.detail);
});
```

## Data and grading limitations

The HTML's JavaScript is student-visible and can be modified. The stored grade
is therefore the result reported by the student's device, not a server-verified
score. The app prevents normal repeat submissions, but database constraints and
authentication are required to enforce ownership and one-attempt rules.
