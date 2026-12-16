import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shobaki_academy/model/pdf_model.dart';
import 'package:shobaki_academy/services/device_guard.dart';
import 'package:shobaki_academy/services/locale_db.dart';
import 'package:shobaki_academy/theme.dart';
import 'package:shobaki_academy/utils/image_utils.dart';
import 'package:shobaki_academy/utils/responsive_utils.dart';
import 'package:shobaki_academy/view/enrolled_topics/topic_page.dart';
import 'package:shobaki_academy/view/results/results_page.dart';
import 'package:shobaki_academy/view/sub/exam_page.dart';
import 'package:shobaki_academy/view/sub/homework_page.dart';
import 'package:shobaki_academy/view/sub/video_player_view.dart';

enum CardTypes {
  topic,
  enrolledTopic,
  wrongQuestions,
  lecture,
  video,
  book,
  homework,
  exam,
}

class CardFooterAction {
  const CardFooterAction({
    required this.label,
    required this.navPage,
    this.isCompleted = false,
    this.resultLabel,
    this.onReturn,
  });

  final String label;
  final Widget navPage;
  final bool isCompleted;
  final String? resultLabel;
  final VoidCallback? onReturn;
}

enum SignupModelTypes { formFields, selectList }

class CardModel extends StatelessWidget {
  final CardTypes type;
  final String title;
  final String description;
  final Widget? note;
  final String? navLabel;
  final String id;
  final String? topicId;
  final String? url;
  final String? subTopicKey;
  final String? lectureTitle;
  final String? lectureId;
  final Widget? nav;
  final String? thumbnail;
  final int? questionsNumber;
  final int? examDuration;
  final int? grade;
  final int? maxGrade;
  final bool? isLocked;
  final List<CardFooterAction> footerActions;
  final Future<bool> Function()? interactionGuard;

  /// Raw `topics.library_id` forwarded to [VideoPlayerView] for video cards.
  final Object? bunnyLibraryId;
  final VoidCallback? onTap;
  final TextDirection? textDirection;

  const CardModel({
    super.key,
    required this.type,
    required this.title,
    required this.description,
    required this.id,
    this.note,
    this.navLabel,
    this.nav,
    this.url,
    this.subTopicKey,
    this.lectureTitle,
    this.lectureId,
    this.thumbnail,
    this.topicId,
    this.examDuration,
    this.questionsNumber,
    this.grade,
    this.maxGrade,
    this.isLocked,
    this.footerActions = const [],
    this.interactionGuard,
    this.bunnyLibraryId,
    this.onTap,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    switch (type) {
      case CardTypes.topic:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel: navLabel,
          note: note,
          navPage: nav,
          onTap: onTap,
          textDirection: textDirection,
        );
      case CardTypes.enrolledTopic:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel: 'تصفح المحتوى',
          navPage: TopicPage(topicId: id),
          onTap: onTap,
          textDirection: textDirection,
        );
      case CardTypes.lecture:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel: navLabel,
          navPage: nav,
          onTap: onTap,
          textDirection: textDirection,
          isLocked: isLocked,
          footerActions: footerActions,
          interactionGuard: interactionGuard,
        );
      case CardTypes.video:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          note: note,
          navlabel: 'بدء المشاهدة',
          navPage: VideoPlayerView(
            videoUrl: url!,
            bunnyLibraryId: bunnyLibraryId,
            lectureTitle: lectureTitle,
            lectureId: lectureId,
          ),
          onTap: onTap,
          textDirection: textDirection,
        );
      case CardTypes.book:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel: 'بدء القراءة',
          navPage: PdfModel(),
          onTap: onTap,
          textDirection: textDirection,
        );
      case CardTypes.homework:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel: navLabel ?? (onTap == null ? 'بدء الواجب' : 'عرض النتيجة'),
          navPage:
              nav ??
              (topicId == null
                  ? null
                  : HomeworkPage(topicId: topicId!, id: id)),
          questionsNumber: questionsNumber,
          grade: grade,
          maxGrade: maxGrade,
          onTap: onTap,
          textDirection: textDirection,
        );
      case CardTypes.exam:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel:
              navLabel ?? (onTap == null ? 'بدء الامتحان' : 'عرض النتيجة'),
          navPage:
              nav ??
              (topicId == null ? null : ExamPage(id: id, topicId: topicId!)),
          questionsNumber: questionsNumber,
          examDuration: examDuration,
          grade: grade,
          maxGrade: maxGrade,
          onTap: onTap,
          textDirection: textDirection,
        );
      case CardTypes.wrongQuestions:
        return _SimpleCard(
          title: title,
          thumbnail: thumbnail,
          navlabel: 'عرض الاخطاء',
          navPage: nav != null ? nav! : ResultsPage(),
          onTap: onTap,
          textDirection: textDirection,
        );
    }
  }
}

/// Apple-style card with overlaid title, metadata row, subtle action link
class _SimpleCard extends StatefulWidget {
  final String title;
  final String? thumbnail;
  final String? navlabel;
  final Widget? note;
  final Widget? navPage;
  final int? questionsNumber;
  final int? examDuration;
  final int? grade;
  final int? maxGrade;
  final bool? isLocked;
  final List<CardFooterAction> footerActions;
  final Future<bool> Function()? interactionGuard;
  final VoidCallback? onTap;
  final TextDirection? textDirection;

  const _SimpleCard({
    required this.title,
    required this.navlabel,
    required this.navPage,
    this.thumbnail,
    this.note,
    this.questionsNumber,
    this.examDuration,
    this.grade,
    this.maxGrade,
    this.isLocked,
    this.footerActions = const [],
    this.interactionGuard,
    this.onTap,
    this.textDirection,
  });

  @override
  State<_SimpleCard> createState() => _SimpleCardState();
}

class _SimpleCardState extends State<_SimpleCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _hoverController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;
  late Animation<double> _shadowAnimation;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _hoverController, curve: Curves.easeOutCubic),
    );
    _rotationAnimation = Tween<double>(begin: 0.0, end: 8 * math.pi / 180)
        .animate(
          CurvedAnimation(parent: _hoverController, curve: Curves.easeOutCubic),
        );
    _shadowAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _hoverController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTiny = screenWidth < 280;
    final isSmall = screenWidth < 360;
    final radius = ResponsiveUtils.cardRadius(context);
    final isLocked = widget.isLocked ?? (widget.navlabel == null);

    return Directionality(
      textDirection: widget.textDirection ?? TextDirection.rtl,
      child: MouseRegion(
        cursor: isLocked ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) => _hoverController.forward(),
        onExit: (_) => _hoverController.reverse(),
        child: GestureDetector(
          onTap: isLocked
              ? null
              : () async {
                  if (widget.interactionGuard != null &&
                      !await widget.interactionGuard!.call()) {
                    return;
                  }
                  if (!context.mounted) return;
                  if (widget.onTap != null) {
                    widget.onTap!();
                  } else if (widget.navPage != null) {
                    _navigate(context);
                  }
                },
          child: AnimatedBuilder(
            animation: _hoverController,
            builder: (context, child) {
              final showAccent = _shadowAnimation.value > 0.5;
              final shadow = showAccent
                  ? AppTheme.cardShadowLifted
                  : [AppTheme.cardShadow];
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..scale(_scaleAnimation.value)
                  ..rotateZ(_rotationAnimation.value),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border(
                      top: BorderSide(
                        color: showAccent ? primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    boxShadow: shadow,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: child,
                  ),
                ),
              );
            },
            child: Stack(
              fit: StackFit.loose,
              children: [
                AbsorbPointer(
                  absorbing: isLocked,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildImageArea(context, primary, radius, isTiny),
                      _buildMetadataRow(context, primary, isTiny, isSmall),
                      if (widget.navlabel != null)
                        _buildActionRow(context, primary),
                      if (widget.footerActions.isNotEmpty)
                        _buildFooterActions(context, primary),
                    ],
                  ),
                ),
                if (isLocked) _buildLockedOverlay(context, radius),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageArea(
    BuildContext context,
    Color primary,
    double radius,
    bool isTiny,
  ) {
    return Stack(
      children: [
        AspectRatio(
          aspectRatio: ResponsiveUtils.cardImageAspectRatio(context),
          child: ImageUtils.networkWithFallback(
            widget.thumbnail,
            fit: BoxFit.fill,
            context: context,
            placeholder: _imagePlaceholder(isTiny),
          ),
        ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.6),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 10,
          child: Text(
            widget.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: isTiny ? 13 : 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetadataRow(
    BuildContext context,
    Color primary,
    bool isTiny,
    bool isSmall,
  ) {
    final hasGrade = widget.grade != null;
    final hasInfo =
        widget.questionsNumber != null || widget.examDuration != null;
    final hasNote = widget.note != null && !isTiny;

    if (!hasGrade && !hasInfo && !hasNote) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 10, 12, hasNote ? 4 : 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (hasGrade)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTiny ? 5 : (isSmall ? 6 : 8),
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    widget.maxGrade != null
                        ? '${widget.grade}/${widget.maxGrade}'
                        : '${widget.grade}',
                    style: TextStyle(
                      fontSize: isTiny ? 9 : (isSmall ? 10 : 11),
                      color: primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (hasGrade && hasInfo) const SizedBox(width: 8),
              if (hasInfo)
                Flexible(
                  child: widget.questionsNumber != null
                      ? _InfoChip(
                          icon: Icons.quiz_outlined,
                          label: '${widget.questionsNumber} أسئلة',
                          isTiny: isTiny,
                          isSmall: isSmall,
                        )
                      : _InfoChip(
                          icon: Icons.access_time,
                          label: '${widget.examDuration} د',
                          isTiny: isTiny,
                          isSmall: isSmall,
                        ),
                ),
            ],
          ),
          if (hasNote)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: widget.note!,
            ),
        ],
      ),
    );
  }

  Widget _buildActionRow(BuildContext context, Color primary) {
    final isLtr =
        (widget.textDirection ?? TextDirection.rtl) == TextDirection.ltr;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              widget.navlabel!,
              textAlign: TextAlign.start,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            isLtr
                ? Icons.arrow_forward_ios_rounded
                : Icons.arrow_back_ios_new_rounded,
            color: primary,
            size: 11,
          ),
        ],
      ),
    );
  }

  Widget _buildFooterActions(BuildContext context, Color primary) {
    final buttons = <Widget>[
      for (var index = 0; index < widget.footerActions.length; index++)
        _buildFooterActionButton(context, primary, index),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Stack vertically on mobile viewports, on narrow cards where two
          // side-by-side buttons would crop Arabic labels, or when any action
          // is completed and includes a score label.
          final stackVertically =
              ResponsiveUtils.isPhone(context) ||
              widget.footerActions.any((action) => action.isCompleted) ||
              (widget.footerActions.length > 1 && constraints.maxWidth < 210);

          return stackVertically
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < buttons.length; index++) ...[
                      if (index > 0) const SizedBox(height: 8),
                      buttons[index],
                    ],
                  ],
                )
              : Row(
                  children: [
                    for (var index = 0; index < buttons.length; index++) ...[
                      if (index > 0) const SizedBox(width: 8),
                      Expanded(child: buttons[index]),
                    ],
                  ],
                );
        },
      ),
    );
  }

  Widget _buildFooterActionButton(
    BuildContext context,
    Color primary,
    int index,
  ) {
    final action = widget.footerActions[index];
    final label = action.isCompleted
        ? '${action.label} · ${action.resultLabel ?? 'تم الحل'}'
        : action.label;

    return OutlinedButton.icon(
      onPressed: () async {
        if (widget.interactionGuard != null &&
            !await widget.interactionGuard!.call()) {
          return;
        }
        if (!context.mounted) return;
        final didComplete = await _navigate(context, action.navPage);
        if (didComplete && context.mounted) {
          action.onReturn?.call();
        }
      },
      icon: Icon(
        action.isCompleted
            ? Icons.check_circle_outline
            : Icons.assignment_outlined,
        size: 18,
      ),
      label: Text(
        label,
        // Results are formatted as "score/max". Force LTR so the fraction
        // keeps its natural order inside the Arabic UI.
        textDirection: action.isCompleted ? TextDirection.ltr : null,
        textAlign: action.isCompleted ? TextAlign.center : TextAlign.start,
        maxLines: action.isCompleted ? 2 : 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: primary,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        visualDensity: VisualDensity.compact,
        side: BorderSide(color: primary.withValues(alpha: 0.3)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildLockedOverlay(BuildContext context, double radius) {
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 0.75, sigmaY: 0.75),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, color: Colors.white70, size: 18),
                const SizedBox(width: 8),
                Text(
                  'غير متاح',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _navigate(BuildContext context, [Widget? destination]) async {
    final page = destination ?? widget.navPage;
    if (page == null) return false;
    final userData = _getUserData();
    final isGuestOrReviewer =
        userData != null &&
        (userData['email'] == 'guest@example.com' ||
            userData['email'] == 'appletestaccount#97111111111111@gmail.com');
    if (isGuestOrReviewer) {
      final result = await Get.to(
        () => page,
        transition: Transition.fade,
        preventDuplicates: false,
        duration: const Duration(milliseconds: 350),
      );
      return result == true;
    }
    final DeviceGuardController guard = Get.find<DeviceGuardController>();
    final isAllowed = await guard.checkNow();
    if (isAllowed == false) return false;
    final result = await Get.to(
      () => page,
      transition: Transition.leftToRightWithFade,
      preventDuplicates: false,
      duration: const Duration(milliseconds: 450),
    );
    return result == true;
  }

  Map? _getUserData() {
    try {
      final services = Get.find<LocalDB>();
      final localDb = services.sharedPref;
      final jsonUserData = localDb?.getString('UserData');
      if (jsonUserData == null || jsonUserData.isEmpty) return null;
      final decoded = jsonDecode(jsonUserData);
      if (decoded is Map) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  Widget _imagePlaceholder(bool isTiny) => Container(
    color: Colors.grey[200],
    child: Icon(
      Icons.image_not_supported,
      color: Colors.grey[400],
      size: isTiny ? 30 : 40,
    ),
  );
}

/// Small reusable info chip (questions count / duration)
class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isTiny;
  final bool isSmall;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.isTiny,
    required this.isSmall,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: isTiny ? 10 : 12, color: Colors.black54),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: isTiny ? 8 : (isSmall ? 9 : 10),
            color: Colors.black54,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
