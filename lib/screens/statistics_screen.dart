import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/db.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

const _monthNames = [
  '1-р сар',
  '2-р сар',
  '3-р сар',
  '4-р сар',
  '5-р сар',
  '6-р сар',
  '7-р сар',
  '8-р сар',
  '9-р сар',
  '10-р сар',
  '11-р сар',
  '12-р сар',
];

/// Нэг сарын орлого, зарлага.
class _Month {
  final DateTime start;
  double income = 0;
  double expense = 0;
  _Month(this.start);
  String get label => '${start.month}-р';
  String get fullLabel => '${start.year} оны ${_monthNames[start.month - 1]}';
}

const _sliceColors = [
  Color(0xFF438883),
  Color(0xFFF95B51),
  Color(0xFFFFB547),
  Color(0xFF6C8CF5),
  Color(0xFF9B6BD6),
  Color(0xFFB0BEC5),
];

/// Статистик: сүүлийн 6 сарын орлого/зарлагын багана график,
/// зарлагын ангиллын дугуй график, хамгийн их зарлагууд.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  int _selected = 5; // сүүлийн сар

  List<_Month> _months(List<TxModel> list) {
    final now = DateTime.now();
    final months = [
      for (int i = 5; i >= 0; i--) _Month(DateTime(now.year, now.month - i)),
    ];
    for (final t in list) {
      for (final m in months) {
        if (t.date.year == m.start.year && t.date.month == m.start.month) {
          if (t.isIncome) {
            m.income += t.amount;
          } else {
            m.expense += t.amount;
          }
        }
      }
    }
    return months;
  }

  List<MapEntry<String, double>> _slices(List<TxModel> list, _Month month) {
    final byTitle = <String, double>{};
    for (final t in list.where((t) =>
        !t.isIncome &&
        t.date.year == month.start.year &&
        t.date.month == month.start.month)) {
      byTitle[t.title] = (byTitle[t.title] ?? 0) + t.amount;
    }
    final sorted = byTitle.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.length <= 5) return sorted;
    final rest = sorted.skip(5).fold<double>(0, (s, e) => s + e.value);
    return [...sorted.take(5), MapEntry('Бусад', rest)];
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: child,
      );

  Widget _legendDot(Color c, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(fontSize: 13, color: AppColors.grey)),
        ],
      );

  Widget _stat(String label, double value, Color color) => Expanded(
        child: Column(
          children: [
            Text(label,
                style: const TextStyle(fontSize: 12, color: AppColors.grey)),
            const SizedBox(height: 4),
            FittedBox(
              child: AnimatedMoney(value,
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: color)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Статистик',
      action: const BellButton(),
      onBack: () => tabIndex.value = 0,
      child: StreamBuilder<List<TxModel>>(
        stream: Db.transactions(),
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState('Алдаа: ${snap.error}',
                icon: Icons.error_outline);
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          final months = _months(list);
          final month = months[_selected];
          final slices = _slices(list, month);
          final spent = slices.fold<double>(0, (s, e) => s + e.value);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 90),
            children: [
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Сүүлийн 6 сар',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                        _legendDot(AppColors.income, 'Орлого'),
                        const SizedBox(width: 12),
                        _legendDot(AppColors.expense, 'Зарлага'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 190,
                      child: _BarChart(
                        months: months,
                        selected: _selected,
                        onSelect: (i) => setState(() => _selected = i),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text('Сарыг дарж дэлгэрэнгүйг харна.',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.lightGrey)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _card(
                child: Column(
                  children: [
                    Text(month.fullLabel,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _stat('Орлого', month.income, AppColors.income),
                        _stat('Зарлага', month.expense, AppColors.expense),
                        _stat('Үлдэгдэл', month.income - month.expense,
                            AppColors.text),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Зарлагын бүтэц',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    if (slices.isEmpty)
                      const EmptyState('Энэ сард зарлага алга.',
                          icon: Icons.pie_chart_outline)
                    else
                      Row(
                        children: [
                          SizedBox(
                            width: 130,
                            height: 130,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(_selected),
                              tween: Tween(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 800),
                              curve: Curves.easeOutCubic,
                              builder: (_, t, __) => CustomPaint(
                                painter: _DonutPainter(
                                  values: [for (final s in slices) s.value],
                                  progress: t,
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('Нийт',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.grey)),
                                      Text(money(spent),
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              children: [
                                for (int i = 0; i < slices.length; i++)
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: _sliceColors[
                                                i % _sliceColors.length],
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(slices[i].key,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 13)),
                                        ),
                                        Text(
                                          '${(slices[i].value / spent * 100).round()}%',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Text('Хамгийн их зарлага',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              if (slices.isEmpty)
                const EmptyState('Зарлагын гүйлгээ алга.')
              else
                for (final e in slices.where((e) => e.key != 'Бусад'))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        BrandLogo(e.key),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(e.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w500)),
                        ),
                        Text('- ${money(e.value)}',
                            style: const TextStyle(
                                color: AppColors.expense,
                                fontSize: 16,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Сар бүрийн орлого/зарлагын хос багана. Баганыг дарж сар сонгоно.
class _BarChart extends StatelessWidget {
  final List<_Month> months;
  final int selected;
  final ValueChanged<int> onSelect;
  const _BarChart(
      {required this.months, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final top = months.fold<double>(
        0, (m, e) => math.max(m, math.max(e.income, e.expense)));
    return LayoutBuilder(builder: (context, box) {
      final barArea = box.maxHeight - 26;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (int i = 0; i < months.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: i == selected ? AppColors.pill : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: barArea - 6,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _bar(months[i].income, top, barArea - 6,
                                AppColors.income),
                            const SizedBox(width: 3),
                            _bar(months[i].expense, top, barArea - 6,
                                AppColors.expense),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 26,
                        child: Center(
                          child: Text(months[i].label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: i == selected
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: i == selected
                                    ? AppColors.primary
                                    : AppColors.grey,
                              )),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _bar(double value, double top, double maxH, Color color) {
    final h = top <= 0 ? 0.0 : (value / top) * (maxH - 4);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: h),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Container(
        width: 10,
        height: math.max(v, value > 0 ? 3 : 0),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final double progress;
  const _DonutPainter({required this.values, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (s, v) => s + v);
    if (total <= 0) return;
    final stroke = size.width * 0.16;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = const Color(0xFFF0F2F2));
    var start = -math.pi / 2;
    for (int i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2 * progress;
      canvas.drawArc(
          rect,
          start,
          math.max(sweep - 0.03, 0.001),
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = _sliceColors[i % _sliceColors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.values != values;
}
