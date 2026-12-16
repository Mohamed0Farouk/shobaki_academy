---
name: shobaki-html-assessment
description: Create Shobaki Academy HTML exams and homework from source questions using the exact bilingual Haykal reference question style, with app-compatible submission and review.
---

# Shobaki HTML Assessment Authoring

Create one uploadable HTML document for each exam or homework, keeping its
question data and application logic in the document. Use this skill when the
user asks to turn a PDF or question list into a Shobaki Academy assessment,
revise an assessment, or test its submit/review behavior.

## Gather requirements

- If no question PDF or question list is attached, ask the user to provide it.
  Do not invent questions and present them as extracted from a source.
- Confirm missing requirements that affect the assessment: grade level,
  question selection, duration, and scoring where the source is unclear. The
  reference style is bilingual Arabic/English; preserve source wording and
  translate faithfully when the other language is needed. Ask if a translation
  would be ambiguous.
- Preserve the source's question meaning, answer choices, units, and diagrams.
  If a diagram cannot be reproduced faithfully, identify the limitation and ask
  how the user wants it handled.
- Produce a student-facing assessment, not an answer-key-only document.

## Required reference style

The supplied “Interactive Haykal Exams” reference and the specification below
are the canonical visual and interaction target for questions. If that
reference file is unavailable in a later session, follow this embedded
specification. Do not replace it with a generic quiz, plain form, or a new
visual theme. Match its question structure and visual language; use the
supplied PDF/list for the actual question content. Do not copy questions,
answer keys, explanations, or other exam content from the reference.

- Use the reference palette and surfaces: pale slate page background
  (`#f8fafc`), white rounded question cards with fine slate borders and subtle
  shadows, deep-slate hero/header surfaces, and cyan-blue brand accent
  (`#00A4E4`). Use teal for written-question sections, emerald for correct
  answers, rose for incorrect answers, and amber for flagged/partial-credit
  states.
- Use Inter-style English text and Cairo-style Arabic text. Show Arabic and
  English prompts together by default, with the reference’s compact
  Both / Arabic / English language switch. Keep math notation isolated
  left-to-right inside Arabic text and render display math clearly.
- Match the reference page hierarchy: slim sticky top bar with language mode,
  timer controls, and a thin progress bar; dark gradient bilingual exam hero;
  then a responsive question workspace with the question list and a sticky
  answer-sheet navigator on wide screens. Stack the navigator and questions
  cleanly on narrow screens.
- **No Date or Student-Metadata Fields**: Do NOT add any date input, date
  picker, date display field, student name field, student ID field, or
  class/section field anywhere in the assessment header or body. The app
  already authenticates the student and records timestamps on submission.
- **No Print or Download Buttons — Submit Button Only**: Do NOT include Print,
  Download, Export, Save-as-PDF, or Share buttons anywhere in the top bar,
  hero, answer sheet, footer, or review/results view (no `window.print()`, no
  download links or handlers). The only completion action is the **Submit**
  button (which is disabled or hidden in read-only review mode).
- Match the reference question card anatomy: number and Arabic-number badges,
  source/topic reference where available, points, optional HOTS badge only
  when supported by the source, and a flag-for-review control. Show Arabic
  and English prompts in separate readable blocks, followed by any source
  table, diagram/graph, answer controls, and score/explanation area.
- **BiDi & Arabic Title / Unit-Code Isolation**: In Arabic titles, hero
  headings, subtitles, and source/topic reference badges, never let Unicode
  bidirectional reordering mirror numbers or unit/lesson codes (for example,
  `U4 L1` appearing as `U1 L4` or `L1 U4`). Wrap every Latin/alphanumeric code,
  unit/lesson tag (`U4 L1`, `U4-L1`, `Ch. 4 Sec. 1`), number range, or formula
  inside Arabic text as **one single atomic span** with `dir="ltr"` and
  `unicode-bidi: isolate`:
  ```html
  <span dir="ltr" class="ltr-isolate">U4 L1</span>
  ```
  with CSS `.ltr-isolate { direction: ltr; unicode-bidi: isolate; display: inline-block; }`.
  Never split `U4` and `L1` across separate nodes inside an RTL block.
- **LTR Answer Keys & Option Displays**: Set `dir="ltr"` (and
  `unicode-bidi: isolate` when inline inside Arabic text) on:
  - all MCQ option key badges (`A`, `B`, `C`, `D`) and numeric/symbolic/English
    choice expressions;
  - all correct-answer key callouts and written expected-answer keys;
  - the answer-sheet navigator number grid; and
  - all written math/numeric input fields.
  If an MCQ option is purely Arabic prose, keep the prose readable in RTL while
  keeping its option key badge and any embedded math strictly LTR; for
  numeric, symbolic, or English choices and all answer-key displays, enforce
  `dir="ltr"` on the full choice/answer-key container so negative signs
  (`-3/2`), fractions, and coordinates `(2, -5)` never reverse.
- For multiple-choice questions, use the reference’s selectable option cards
  with a prominent A/B/C/D badge, responsive grid, clear selected state, and
  distinct correct/incorrect states after grading. Preserve the source’s
  number and order of choices; do not force four choices when the source has a
  different count. Use small SVG previews for graph choices when the source
  contains graph-based options.
- For structured written questions:
  - Use grouped, labeled answer fields that follow source subparts (a, b, etc.),
    with a shaded field group and the reference-style optional work/steps
    scratchpad.
  - **Format-Only `e.g.` Placeholders (Never Reveal the Answer)**: Every
    written input's `placeholder`, helper text, or `e.g.` hint MUST show only a
    generic syntax/format example using clearly unrelated dummy values (e.g.,
    `e.g. a/b or 7/4`, `e.g. x^2 + 3`, `e.g. (2, 5)`). NEVER place the
    correct answer—or a rounded, equivalent, or near-copy form of the correct
    answer—in any `placeholder`, `e.g.` hint, or label.
  - **Enter-Key Confirmation on Written Inputs**: Attach a `keydown` handler
    (`event.key === 'Enter'`) to every single-line written answer `<input>`:
    1. Call `event.preventDefault()` so pressing Enter never submits the form or
       reloads the page.
    2. Trim/record the current input value and immediately update the
       question's answered state, progress bar, and answer-sheet navigator.
    3. Show clear visual confirmation feedback on the field (e.g., a confirmed
       border state and inline confirmed checkmark badge while keeping the
       input editable until final submission; clear the confirmed badge if the
       student edits the value again until re-confirmed).
    4. Move focus smoothly to the next written input in the same question, or
       call `input.blur()` on the final input so mobile keyboards dismiss
       cleanly. Set `enterkeyhint="next"` on intermediate inputs and
       `enterkeyhint="done"` on the final input of a question.
  - **Math Symbol Quick-Insert Toolbar in Written Questions**: Every written
    question (or active written input group) MUST include a touch-friendly,
    `dir="ltr"` **Math Symbol Toolbar** directly adjacent to the answer inputs
    so students can easily enter math symbols on mobile and desktop.
    - Render every toolbar button face using **KaTeX** (matching the exact
      KaTeX typography used in question prompts — NEVER raw ASCII or plain
      system-font Unicode symbols like `/`, `^`, `√()`, `∛`, `<=`, or `!=`):
      - Core KaTeX-rendered buttons: fraction `\frac{\square}{\square}`,
        division `\div`, powers `x^{2}`, `x^{3}`, `x^{\square}`, roots
        `\sqrt{\square}`, `\sqrt[3]{\square}` (and `\sqrt[n]{\square}` when
        needed), operators/relations `\pm`, `\times`, `-` (math minus), `=`,
        `\neq`, `\le`, `\ge`, `\approx`, constants/grouping `\pi`, `\infty`,
        `^{\circ}`, `(\square)`, `|\square|`, `,` (plus topic-relevant KaTeX
        symbols such as `\theta`, `\angle`, `\in`, `\cup`, `\cap`, `\emptyset`
        when needed).
      - Provide clean HTML/CSS math fallbacks (stacked fraction, `<sup>`,
        radical + vinculum) on button faces when KaTeX CDN is offline, and
        include descriptive `aria-label` and `title` attributes on each button.
    - Use `type="button"` and `onmousedown="event.preventDefault()"` (or
      equivalent pointer handling) so tapping a symbol button does not blur
      the active input.
    - Insert clean expression tokens/templates at the active (or last-focused)
      input's `selectionStart`/`selectionEnd` cursor position (placing the
      caret inside `()` or the first slot for templates such as `()/()`, `^()`,
      `sqrt()`, `cbrt()`, and `()`), dispatch an `input` event / state update
      immediately, enforce touch-friendly targets (≥ 36–44px), and hide or
      disable the toolbar in read-only review mode.
  - **Live KaTeX Preview for Written Inputs**: Pair every written math input
    with a live `dir="ltr"` **KaTeX preview** (inline or directly below the
    input) that translates the student's typed text — fractions (`a/b` or
    `(a)/(b)`), exponents (`^`), roots (`sqrt(...)`/`cbrt(...)`), `pi`, `inf`,
    `<=`, `>=`, `!=`, `+-`, `deg`, and Arabic-Indic digits (`٠-٩`) — into real
    KaTeX notation in real time. Use `throwOnError: false` and a safe parser
    fallback so half-typed or unbalanced expressions never crash or flash red
    KaTeX error strings. Keep the underlying `savedSubmission.answers` payload
    as a clean, deterministic plain string, while rendering both the student's
    confirmed/saved answer and expected answer key with KaTeX (with CSS
    fallback offline) in confirmed and review states.
  - **Grader Normalization & Partial Credit**: Accept equivalent numeric forms
    such as fractions and decimals when mathematically appropriate, and
    normalize all KaTeX-toolbar templates and ASCII/Unicode equivalents
    (`()/()`, `a/b` ↔ `÷`, `−` ↔ `-`, `×`/`·` ↔ `*`, `²` ↔ `^2`, `³` ↔ `^3`,
    `^()`, `sqrt(...)`/`√(...)`/`√x`, `cbrt(...)`/`∛(...)`/`∛x`, `pi` ↔ `π`,
    `inf` ↔ `∞`, `<=` ↔ `≤`, `>=` ↔ `≥`, `!=` ↔ `≠`, `+-` ↔ `±`, `deg` ↔ `°`,
    `٠-٩` ↔ `0-9`). Award partial credit by explicitly defined subpart
    weights. Do not auto-grade prose or symbolic algebra using a guessed
    numeric tolerance.
- Recreate supplied tables, diagrams, and graphs only as needed by the source.
  Use responsive SVG/canvas visuals for graphs; add the reference-style
  play/reset/scrub controls only for graphs that genuinely benefit from
  animation. Never invent graph data or alter a diagram’s meaning for visual
  effect.
- Group question types into reference-style section banners (blue for MCQ,
  teal for written/free-response) when both sections are present. Keep the
  actual question count, duration, section totals, and maximum score from the
  source/configuration; do not copy the reference’s two-exam switcher, 30-item
  count, 100-point total, or 120-minute timer unless explicitly requested.
- Include the compact answer-sheet navigator with answered, unanswered,
  flagged, and (after grading) correct/partial/incorrect states, plus an
  answered counter and progress bar. On touch layouts, preserve the look while
  making interactive targets at least 44px high.
- Use the reference’s confirmation dialog before submission and its
  score/explanation visual language. In read-only review, show the saved score,
  per-question result, and bilingual step-by-step explanation controls. Do not
  offer an active retake/reset in review mode; the app’s one-attempt flow must
  remain intact.

## Mathematical notation and rendering

Pay special attention to mathematical typography in all prompts, options,
tables, written field labels, and explanations—especially **division**,
**powers**, and **roots**:

- **Division & Fractions**:
  - Render fractions as true stacked fractions with a horizontal fraction bar
    using KaTeX `\frac{numerator}{denominator}` or `\dfrac{numerator}{denominator}`
    (and provide a clean CSS `inline-flex` stacked-fraction fallback if KaTeX
    CDN cannot load). Use `÷` (`\div`) for explicit inline division.
  - Always brace numerators and denominators properly (e.g., `\frac{x + 1}{x - 2}`,
    never `\frac x+1 x-2`).
  - Never show raw ASCII slashes like `(x+1)/(x-2)` or unrendered `\frac` in
    displayed math.
- **Powers & Exponents**:
  - Render exponents as true superscripts using KaTeX `base^{exponent}` (with
    clean `<sup>` fallback if KaTeX CDN is unavailable).
  - Always wrap multi-character, negative, fractional, or algebraic exponents in
    curly braces: `10^{-4}`, `x^{2n+1}`, `e^{\frac{x}{2}}`. Preserve exact
    parenthesis grouping on bases (`(-2)^{4}` vs `-2^{4}`).
  - Never leak raw `^` carets in displayed prompts, choices, or explanations.
- **Roots & Radicals**:
  - Render radicals using KaTeX `\sqrt{radicand}` and `\sqrt[n]{radicand}` so
    the radical sign extends cleanly over the full radicand (with a clean CSS
    radical + vinculum overline fallback if offline).
  - Always group the full radicand in braces (e.g., `\sqrt{x + 1}` vs
    `\sqrt{x} + 1`); never display raw `sqrt(...)` or ambiguous ungrouped `√x+1`.
- **Other Math Symbols & Rendering Reliability**:
  - Use proper mathematical symbols and grouping (`×`, `·`, `−`, `±`, `≤`, `≥`,
    `≠`, `≈`, `π`, `°`, `∞`, `\left(...\right)`, `\left|...\right|`).
  - Isolate all math spans/blocks left-to-right (`dir="ltr"`,
    `unicode-bidi: isolate`).
  - Re-run or ensure KaTeX/math rendering covers all prompts, MCQ options,
    tables, written field labels, **written-question Math Symbol Toolbar
    buttons**, **live student-input KaTeX previews**, **restored/expected
    written answers in review mode**, and dynamically revealed explanations
    (including after language toggles and saved-result review restoration), and
    guarantee clean HTML/CSS fallbacks so raw `$...$` delimiters or LaTeX
    commands are never visible to students.

## File requirements

- Return one uploadable HTML document with question data, styles, and
  application logic in the document and no build step or package installation.
  Follow the reference’s Tailwind-like appearance using inline styling rather
  than requiring a Tailwind build. Reference-style font and KaTeX CDN assets may
  be used when the hosted file has network access, but include sensible
  fallbacks and never make assessment submission depend on a CDN.
- Make the layout responsive, keyboard-operable, readable at enlarged text
  sizes, and correctly directed for Arabic/English content.
- Give every question a stable, unique string ID. Keep answer values
  deterministic and machine-readable.
- Use integer points for every question. Ensure the maximum score is positive
  and that the calculated grade is an integer from zero through the maximum.
- If a duration is requested, implement a visible countdown in the page and
  submit the current answers when time expires. The app records elapsed time;
  do not rely on the client timer as a security boundary.
- Never include Supabase credentials, database calls, or private student data.
- Preserve the source question order, text, units, choices, diagrams, and
  intended difficulty. Do not hardcode the reference exam's question count,
  marks, timer, title, or curriculum references into a new assessment.

## Submit contract

The app injects `window.ShobakiAssessment.submit(payload)`. After the student
confirms submission, calculate the score in the page and call the bridge exactly
once with this shape:

```js
window.ShobakiAssessment.submit({
  schema_version: 1,
  grade: 4,
  max_grade: 5,
  answers: {
    question_1: { type: "mcq", selected: "B" },
    question_2: {
      type: "written",
      inputs: { part_a: "3/2", part_b: "-1" }
    }
  },
  question_results: [
    { id: "question_1", grade: 2, max_grade: 2 },
    { id: "question_2", grade: 2, max_grade: 3 }
  ]
});
```

`answers` must contain the student's selected/input values, keyed by stable
question IDs. Use option keys for MCQs and a nested `inputs` object for
structured written answers; include scratchpad text only if it is useful for
review. `question_results` is optional, but when included it should contain
one earned/max score pair per question. Totals must match the visible scoring.
Do not send a percentage in place of `grade`; the app calculates the
percentage. Do not call Supabase from the HTML.

Disable repeat submission within the page after the bridge accepts the
submission. The app saves the result, shows the earned score for five seconds,
then returns to the topic.

## Saved-result review

When a student opens a previously submitted HTML assessment, the app runs the
same HTML file in review mode. It sets
`window.ShobakiAssessment.reviewMode = true`, supplies
`window.ShobakiAssessment.savedSubmission`, and dispatches a
`shobaki-assessment-restore` event whose `detail` is that saved submission.

Implement a restore function that:

1. Re-populates every answer control from `savedSubmission.answers` and
   renders restored written answers and expected answers cleanly with KaTeX
   (not raw ASCII text).
2. Shows the saved `grade`, `max_grade`, and `percentage` in the assessment.
3. Shows correct/incorrect/partial-credit states and bilingual step-by-step
   explanations in the reference style.
4. Disables answer editing, timer controls, math-symbol quick-insert toolbars,
   and submission while review mode is active.
5. Can run both on the restore event and when a saved submission is already
   present at page startup.

Example event handling:

```js
function restoreAssessment(submission) {
  if (!submission) return;
  // Populate controls by stable question ID and render the saved score.
  // Disable editing, math-toolbar insertion, and the submit control.
}

window.addEventListener("shobaki-assessment-restore", function (event) {
  restoreAssessment(event.detail);
});

function restoreIfAvailable() {
  var api = window.ShobakiAssessment;
  if (api && api.reviewMode && api.savedSubmission) {
    restoreAssessment(api.savedSubmission);
  }
}

restoreIfAvailable();
document.addEventListener("DOMContentLoaded", restoreIfAvailable);
```

Do not overwrite `window.ShobakiAssessment`; extend the object supplied by the
app. The app may dispatch the restore event after `DOMContentLoaded`, so the
event listener is required even when startup restoration is also implemented.
In review mode, never call `submit` again.

## Validate before delivery

- Check the complete document for balanced HTML tags, valid JavaScript syntax,
  unique question IDs, preserved source order/content, and a complete answer
  key for every scored question.
- Verify BiDi and LTR rules:
  - All answer keys, MCQ option key badges, numeric/symbolic choices, answer
    navigator grid, and written inputs render LTR (`dir="ltr"`).
  - Arabic titles, headings, and source badges isolate Latin/numeric codes as
    single atomic `<span dir="ltr" class="ltr-isolate">...</span>` elements so
    unit/lesson numbers like `U4 L1` never mirror into `U1 L4`.
- Verify written question UX:
  - No `placeholder`, `e.g.` hint, or helper text contains or leaks the
    correct answer (only clearly unrelated syntax examples appear).
  - Pressing `Enter` in any single-line written `<input>` prevents form
    submission/reload, confirms and records the answer with visual feedback,
    updates the navigator/progress bar, and moves to the next field or blurs on
    the last field.
  - Every written question exposes the touch-friendly `dir="ltr"` math symbol
    toolbar with **KaTeX-rendered math symbols** (no ugly raw ASCII or plain
    Unicode labels) plus offline CSS fallbacks and accessible labels, inserts
    tokens/templates at the cursor without losing input focus, updates a live
    KaTeX preview without crashing or flashing red KaTeX errors on incomplete
    input, and grades all KaTeX-toolbar templates and symbol forms (`()/()`,
    `÷`, `−`, `×`, `^2`/`²`, `^3`/`³`, `sqrt(...)`/`√`, `cbrt(...)`/`∛`,
    `pi`/`π`, `inf`/`∞`, `<=`/`≤`, `>=`/`≥`, `!=`/`≠`, `+-`/`±`, `deg`/`°`,
    Arabic-Indic digits) equivalently.
- Verify math rendering quality:
  - Fractions/division, powers/exponents, and roots/radicals in prompts,
    options, toolbar buttons, live written-answer previews, review-mode answers,
    and explanations render cleanly with no raw `$...$`, `\frac`, `^`, or
    `sqrt(...)` leaks, and with working CSS fallbacks when offline.
- Verify UI restrictions:
  - No Print, Download, Export, or PDF buttons exist (`window.print` is absent);
    only the Submit button completes the assessment.
  - No date input, date picker, or student-metadata form field exists.
- Compare generated question cards against the reference: bilingual prompts,
  badges/points/flag, MCQ option cards or structured written fields,
  answer-sheet states, math direction, and correct/incorrect/explanation
  visuals. Do not claim a visual match if these patterns were omitted.
- Manually verify at least one correct and one incorrect MCQ, zero score, full
  score, and partial written credit where applicable against the source.
- Confirm the submit handler sends the required schema once and that the
  maximum/earned totals match the visible score.
- Test the review handler with a sample `savedSubmission`; verify answers are
  restored, the stored grade is shown, and controls cannot submit again.
- When the app is available, smoke-test the full flow: submit, verify the score
  appears for five seconds and returns to the topic, reopen the assessment,
  then verify the saved answers and score are restored.
- Report tests actually performed. Do not claim a WebView or database test was
  run if only static checks were possible.
