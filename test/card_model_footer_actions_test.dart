import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shobaki_academy/model/card_model.dart';

void main() {
  Widget buildHarness({
    required double viewportWidth,
    required double cardWidth,
    bool homeworkCompleted = false,
  }) {
    return MediaQuery(
      data: MediaQueryData(size: Size(viewportWidth, 800)),
      child: MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: cardWidth,
              child: CardModel(
                type: CardTypes.lecture,
                title: 'Lecture 1',
                description: '',
                id: 'lec-1',
                thumbnail: null,
                navLabel: 'بدء المشاهدة',
                footerActions: [
                  CardFooterAction(
                    label: 'الواجب',
                    isCompleted: homeworkCompleted,
                    resultLabel: homeworkCompleted ? '8/10' : null,
                    navPage: const SizedBox.shrink(),
                  ),
                  const CardFooterAction(
                    label: 'الامتحان',
                    isCompleted: false,
                    navPage: SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder buttonForLabel(String text) {
    return find.ancestor(
      of: find.textContaining(text),
      matching: find.byType(OutlinedButton),
    );
  }

  testWidgets('stacks homework and exam buttons vertically on mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildHarness(viewportWidth: 390, cardWidth: 170),
    );
    await tester.pump();

    final homeworkRect = tester.getRect(buttonForLabel('الواجب'));
    final examRect = tester.getRect(buttonForLabel('الامتحان'));

    expect(examRect.top, greaterThanOrEqualTo(homeworkRect.bottom));
    expect(homeworkRect.left, equals(examRect.left));
    expect(homeworkRect.width, equals(examRect.width));
  });

  testWidgets('stacks footer buttons vertically on narrow card even on tablet/wide viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildHarness(viewportWidth: 1024, cardWidth: 190),
    );
    await tester.pump();

    final homeworkRect = tester.getRect(buttonForLabel('الواجب'));
    final examRect = tester.getRect(buttonForLabel('الامتحان'));

    expect(examRect.top, greaterThanOrEqualTo(homeworkRect.bottom));
    expect(homeworkRect.left, equals(examRect.left));
    expect(homeworkRect.width, equals(examRect.width));
  });

  testWidgets('places uncompleted footer buttons side-by-side on wide desktop card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildHarness(viewportWidth: 1280, cardWidth: 280),
    );
    await tester.pump();

    final homeworkRect = tester.getRect(buttonForLabel('الواجب'));
    final examRect = tester.getRect(buttonForLabel('الامتحان'));

    expect(homeworkRect.top, equals(examRect.top));
    expect(homeworkRect.overlaps(examRect), isFalse);
  });

  testWidgets('stacks footer buttons vertically on desktop when an action is completed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildHarness(
        viewportWidth: 1280,
        cardWidth: 280,
        homeworkCompleted: true,
      ),
    );
    await tester.pump();

    final homeworkRect = tester.getRect(buttonForLabel('الواجب'));
    final examRect = tester.getRect(buttonForLabel('الامتحان'));

    expect(examRect.top, greaterThanOrEqualTo(homeworkRect.bottom));
    expect(homeworkRect.left, equals(examRect.left));
    expect(homeworkRect.width, equals(examRect.width));
  });
}
