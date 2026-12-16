import 'package:animate_do/animate_do.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shobaki_academy/controller/results_controller.dart';
import 'package:shobaki_academy/services/statics.dart';
import 'package:shobaki_academy/theme.dart';
import 'package:shobaki_academy/utils/constants.dart';
import 'package:shobaki_academy/utils/responsive_utils.dart';

class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key, this.controller, this.autoLoad = true});

  final ResultsController? controller;
  final bool autoLoad;

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  static const Color _homeworkTeal = Color(0xFF0D9488);
  late final ResultsController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controller ??
        (Get.isRegistered<ResultsController>()
            ? Get.find<ResultsController>()
            : Get.put(ResultsController()));
    if (widget.autoLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _controller.loadResults();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = ResponsiveUtils.getDeviceType(context);
    final isPhone = device == DeviceType.phone;
    final isTablet = device == DeviceType.tablet;
    final hPad = isPhone ? 12.0 : (isTablet ? 24.0 : 20.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: isPhone
            ? SafeArea(child: _buildBody(context, hPad: hPad, isPhone: true))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppConstants.contentMaxWidth,
                  ),
                  child: _buildBody(context, hPad: hPad, isPhone: false),
                ),
              ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required double hPad,
    required bool isPhone,
  }) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, isPhone ? 10 : 14, hPad, 0),
          child: _buildTopBar(context, isPhone: isPhone),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Obx(() {
            if (_controller.isLoading.value && _controller.totalCount == 0) {
              return Center(child: loading(context));
            }

            if (_controller.errorMessage.value.isNotEmpty &&
                _controller.totalCount == 0) {
              return _buildErrorState(context);
            }

            if (_controller.totalCount == 0) {
              return _buildEmptyState(
                context,
                icon: Icons.assignment_turned_in_outlined,
                title: 'لا توجد نتائج بعد',
                subtitle: 'ستظهر هنا درجات الاختبارات والواجبات بعد إتمامها',
              );
            }

            final filter = _controller.activeFilter.value;
            final showExams =
                filter == ResultsFilter.all || filter == ResultsFilter.exams;
            final showHomeworks =
                filter == ResultsFilter.all ||
                filter == ResultsFilter.homeworks;

            final exams = showExams
                ? _controller.filteredExams
                : const <Map<String, dynamic>>[];
            final homeworks = showHomeworks
                ? _controller.filteredHomeworks
                : const <Map<String, dynamic>>[];

            final scrollContent = SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                hPad,
                4,
                hPad,
                isPhone ? 80.0 : 24.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildFilterAndSummaryBar(context),
                  const SizedBox(height: 18),
                  if (exams.isEmpty && homeworks.isEmpty)
                    _buildEmptySearchState(context)
                  else ...[
                    if (showExams && exams.isNotEmpty) ...[
                      _buildSectionHeader(
                        context,
                        title: 'الاختبارات',
                        count: exams.length,
                        icon: Icons.quiz_outlined,
                        gradientColors: [
                          Theme.of(context).colorScheme.primary,
                          Colors.blue.shade600,
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildResultsGrid(context, exams, isExam: true),
                      if (showHomeworks && homeworks.isNotEmpty)
                        const SizedBox(height: 26),
                    ],
                    if (showHomeworks && homeworks.isNotEmpty) ...[
                      _buildSectionHeader(
                        context,
                        title: 'الواجبات',
                        count: homeworks.length,
                        icon: Icons.assignment_outlined,
                        gradientColors: [
                          _homeworkTeal,
                          const Color(0xFF0F766E),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildResultsGrid(context, homeworks, isExam: false),
                    ],
                  ],
                ],
              ),
            );

            if (isPhone) {
              return RefreshIndicator(
                onRefresh: () => _controller.loadResults(forceRefresh: true),
                child: scrollContent,
              );
            }
            return scrollContent;
          }),
        ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context, {required bool isPhone}) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Obx(() {
              final hasQuery = _controller.searchQuery.value.isNotEmpty;
              return TextField(
                controller: _controller.searchController,
                textInputAction: TextInputAction.search,
                onChanged: _controller.updateSearchQuery,
                onSubmitted: _controller.updateSearchQuery,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.transparent,
                  hintText: 'ابحث عن اختبار أو واجب...',
                  hintStyle: const TextStyle(color: Colors.black45),
                  prefixIcon: const Icon(Icons.search, color: Colors.black54),
                  suffixIcon: hasQuery
                      ? IconButton(
                          tooltip: 'مسح البحث',
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: _controller.clearSearch,
                        )
                      : null,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: isPhone ? 10 : 14,
                    vertical: isPhone ? 12 : 14,
                  ),
                ),
              );
            }),
          ),
        ),
        if (!isPhone) ...[
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: IconButton(
              tooltip: 'تحديث النتائج',
              icon: Icon(Icons.refresh, color: primary),
              onPressed: () => _controller.loadResults(forceRefresh: true),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterAndSummaryBar(BuildContext context) {
    final activeFilter = _controller.activeFilter.value;
    final avg = _controller.averagePercentage;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildFilterChip(
              context,
              label: 'الكل (${_controller.totalCount})',
              selected: activeFilter == ResultsFilter.all,
              onTap: () => _controller.setFilter(ResultsFilter.all),
            ),
            _buildFilterChip(
              context,
              label: 'الاختبارات (${_controller.exams.length})',
              selected: activeFilter == ResultsFilter.exams,
              onTap: () => _controller.setFilter(ResultsFilter.exams),
            ),
            _buildFilterChip(
              context,
              label: 'الواجبات (${_controller.homeworks.length})',
              selected: activeFilter == ResultsFilter.homeworks,
              onTap: () => _controller.setFilter(ResultsFilter.homeworks),
            ),
          ],
        ),
        if (avg != null) _buildAverageBadge(avg),
      ],
    );
  }

  Widget _buildFilterChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : Colors.black87,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: primary,
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? primary : Colors.grey.shade300,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildAverageBadge(double averagePercentage) {
    final tone = _scoreToneColor(averagePercentage);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.insights_rounded, size: 16, color: tone),
          const SizedBox(width: 6),
          Text(
            'المتوسط: ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tone,
            ),
          ),
          Text(
            '${averagePercentage.toStringAsFixed(1)}%',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required int count,
    required IconData icon,
    required List<Color> gradientColors,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: gradientColors),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: gradientColors.first.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: gradientColors.first,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResultsGrid(
    BuildContext context,
    List<Map<String, dynamic>> items, {
    required bool isExam,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cols = _gridColumns(width);
        final gap = ResponsiveUtils.cardGridGap(context);
        final cardWidth = (width - (cols - 1) * gap) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: items.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final summary = AssessmentResultSummary.fromRow(
              item,
              isExam: isExam,
            );
            return FadeInUp(
              from: 30,
              delay: Duration(milliseconds: (index * 40).clamp(0, 280)),
              duration: const Duration(milliseconds: 350),
              child: SizedBox(
                width: cardWidth,
                child: _AssessmentResultCard(
                  summary: summary,
                  onTap: () => _controller.onSelectResult(item, isExam: isExam),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  int _gridColumns(double width) {
    if (width < 600) return 1;
    if (width < 950) return 2;
    if (width < 1300) return 3;
    return 4;
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 56, color: Colors.red[300]),
            const SizedBox(height: 14),
            Text(
              _controller.errorMessage.value,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _controller.loadResults(forceRefresh: true),
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(color: Colors.black87),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySearchState(BuildContext context) {
    final hasQuery = _controller.searchQuery.value.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 56, color: Colors.grey[400]),
          const SizedBox(height: 12),
          Text(
            hasQuery
                ? 'لا توجد نتائج مطابقة للبحث'
                : 'لا توجد عناصر في هذا القسم',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (hasQuery) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _controller.clearSearch,
              icon: const Icon(Icons.clear),
              label: const Text('مسح البحث'),
            ),
          ],
        ],
      ),
    );
  }
}

Color _scoreToneColor(double percentage) {
  if (percentage >= 80) return const Color(0xFF10B981);
  if (percentage >= 50) return const Color(0xFFF59E0B);
  return const Color(0xFFEF4444);
}

class _AssessmentResultCard extends StatefulWidget {
  const _AssessmentResultCard({required this.summary, required this.onTap});

  final AssessmentResultSummary summary;
  final VoidCallback onTap;

  @override
  State<_AssessmentResultCard> createState() => _AssessmentResultCardState();
}

class _AssessmentResultCardState extends State<_AssessmentResultCard> {
  static const Color _homeworkTeal = Color(0xFF0D9488);
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final primary = Theme.of(context).colorScheme.primary;
    final accent = summary.isExam ? primary : _homeworkTeal;
    final radius = ResponsiveUtils.cardRadius(context);
    final pct = summary.percentage;
    final toneColor = pct != null ? _scoreToneColor(pct) : accent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: _isHovered
                ? accent.withValues(alpha: 0.45)
                : Colors.grey.shade200,
            width: 1.4,
          ),
          boxShadow: _isHovered
              ? AppTheme.cardShadowLifted
              : [AppTheme.cardShadow],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _PillBadge(
                        label: summary.isExam ? 'اختبار' : 'واجب',
                        icon: summary.isExam
                            ? Icons.quiz_outlined
                            : Icons.assignment_outlined,
                        color: accent,
                      ),
                      if (pct != null)
                        _PillBadge(
                          label: '${pct.toStringAsFixed(1)}%',
                          color: toneColor,
                          textDirection: TextDirection.ltr,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    summary.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                      height: 1.3,
                    ),
                  ),
                  if (summary.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      summary.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (summary.grade != null || pct != null) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (summary.grade != null) ...[
                          Text(
                            'الدرجة: ',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            summary.maxGrade != null
                                ? '${summary.grade} / ${summary.maxGrade}'
                                : '${summary.grade}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: toneColor,
                            ),
                          ),
                        ],
                        if (pct != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (pct / 100).clamp(0.0, 1.0),
                                minHeight: 7,
                                backgroundColor: toneColor.withValues(
                                  alpha: 0.14,
                                ),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  toneColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  if (summary.durationLabel != null ||
                      summary.dateLabel != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        if (summary.durationLabel != null)
                          _MetaItem(
                            icon: Icons.timer_outlined,
                            text: summary.durationLabel!,
                          ),
                        if (summary.dateLabel != null)
                          _MetaItem(
                            icon: Icons.calendar_today_outlined,
                            text: summary.dateLabel!,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Divider(height: 1, color: Colors.grey.shade200),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        summary.canReviewInWebView
                            ? 'مراجعة الإجابات'
                            : 'عرض الإجابات',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                      Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 13,
                        color: accent,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
    required this.label,
    required this.color,
    this.icon,
    this.textDirection,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            textDirection: textDirection,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Text(
          text,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade700,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
