import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  DateTime _day = DateTime.now();

  Future<void> _edit([PlanItem? item]) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PlanEditor(item: item, day: _day)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = DateTime.now();
    if (dayKey(_day).compareTo(dayKey(now)) < 0) _day = now; // left open past midnight
    final items = app.data.plan.where((p) => p.occursOn(_day)).toList()..sort((a, b) => a.start.compareTo(b.start));
    return AppPage(
      title: t('planTitle'),
      floating: FloatingActionButton(
        onPressed: _edit,
        tooltip: t('addPlan'),
        backgroundColor: indigo,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
        children: [
          Text(
            dayKey(_day) == dayKey(now) ? '${t('today')}, ${dayMonth(_day)}' : '${weekday(_day.weekday)}, ${dayMonth(_day)}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _DayTile(
                    day: addDays(now, i),
                    selected: dayKey(addDays(now, i)) == dayKey(_day),
                    onTap: () => setState(() => _day = addDays(now, i)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
              child: Column(
                children: [
                  const IconTile(Icons.event_available_rounded, size: 72),
                  const SizedBox(height: 18),
                  Text(t('emptyPlan'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    t('emptyPlanBody'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, height: 1.5, color: context.pal.muted),
                  ),
                  const SizedBox(height: 22),
                  BigButton(t('addPlan'), onPressed: _edit),
                ],
              ),
            ),
          for (final item in items) Padding(padding: const EdgeInsets.only(bottom: 12), child: _item(app, item)),
        ],
      ),
    );
  }

  Widget _item(AppState app, PlanItem item) {
    final done = item.done.contains(dayKey(_day));
    return Panel(
      padding: const EdgeInsets.fromLTRB(6, 10, 14, 10),
      onTap: () => _edit(item),
      child: Line(
        leading: Checkbox(
          value: done,
          semanticLabel: item.title,
          activeColor: const Color(0xFF12B881),
          side: BorderSide(color: context.pal.muted, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          onChanged: (_) => guarded(
            context,
            () => app.update(
              app.data.copyWith(plan: [for (final p in app.data.plan) p.id == item.id ? p.toggleDone(_day) : p]),
            ),
          ),
        ),
        title: item.title,
        subtitle: '${clock(item.start)} – ${clock(item.end)}',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(goalIcons[item.goal], color: context.pal.accent, size: 22),
            if (item.block) ...[
              const SizedBox(width: 10),
              Icon(Icons.lock_rounded, color: context.pal.good, size: 20, semanticLabel: t('blockNow')),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.day, required this.selected, required this.onTap});
  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${weekday(day.weekday)} ${dayMonth(day)}',
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: selected ? indigo : context.pal.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? indigo : context.pal.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(weekday(day.weekday), style: TextStyle(fontSize: 13, color: selected ? Colors.white : context.pal.muted)),
                const SizedBox(height: 4),
                Text(
                  '${day.day}',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: selected ? Colors.white : context.pal.text),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class PlanEditor extends StatefulWidget {
  const PlanEditor({super.key, this.item, required this.day});
  final PlanItem? item;

  /// The day a one-time item belongs to.
  final DateTime day;

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  late String _goal = widget.item?.goal ?? 'study';
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late int _start = widget.item?.start ?? _nextHour();
  late int _end = widget.item?.end ?? (_nextHour() + 60) % 1440;
  late Set<int> _days = widget.item?.days ?? const {};
  late bool _block = widget.item?.block ?? true;
  late bool _remind = widget.item?.remind ?? true;
  bool _saving = false;

  /// The day of a one-time item. A new one that would already be over today is for tomorrow.
  DateTime get _once {
    final kept = widget.item?.date;
    if (kept != null) return DateTime.parse(kept);
    final now = DateTime.now();
    final over = dayKey(widget.day) == dayKey(now) && _start < _end && _end <= now.hour * 60 + now.minute;
    return over ? addDays(now, 1) : widget.day;
  }

  static int _nextHour() => (DateTime.now().hour + 1) % 24 * 60;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool start) async {
    final now = start ? _start : _end;
    final words = MaterialLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      helpText: inScript(words.timePickerDialHelpText),
      cancelText: t('cancel'),
      confirmText: t('choose'),
      hourLabelText: inScript(words.timePickerHourLabel),
      minuteLabelText: inScript(words.timePickerMinuteLabel),
      initialTime: TimeOfDay(hour: now ~/ 60 % 24, minute: now % 60),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() => start ? _start = minutes : _end = minutes);
  }

  Future<void> _pickGoal() async {
    final goal = await choose(context, title: t('currentGoal'), values: goalLabels(), selected: _goal, icons: goalIcons);
    if (goal != null) setState(() => _goal = goal);
  }

  Future<void> _save() async {
    if (_start == _end) return showNote(context, t('sameTime'));
    final old = widget.item;
    if (old != null && old.block && blockedByStrict(context)) return;
    final title = _title.text.trim();
    final item = PlanItem(
      id: old?.id ?? '${DateTime.now().microsecondsSinceEpoch}',
      title: title.isEmpty ? t('goal_$_goal') : title,
      goal: _goal,
      start: _start,
      end: _end,
      days: _days,
      date: _days.isEmpty ? dayKey(_once) : null,
      block: _block,
      remind: _remind,
      done: old?.done ?? const {},
    );
    await _apply((plan) => old == null ? [...plan, item] : [for (final p in plan) p.id == item.id ? item : p]);
  }

  Future<void> _delete() async {
    final item = widget.item!;
    if (item.block && blockedByStrict(context)) return;
    final yes = await confirm(
      context,
      title: t('deleteAsk'),
      body: t('deleteAskBody', {'name': item.title}),
      yes: t('delete'),
      danger: true,
    );
    if (yes && mounted) await _apply((plan) => plan.where((p) => p.id != item.id).toList());
  }

  Future<void> _apply(List<PlanItem> Function(List<PlanItem> plan) change) async {
    if (_saving) return;
    _saving = true;
    final app = AppScope.read(context);
    final navigator = Navigator.of(context);
    await guarded(context, () async {
      await app.update(app.data.copyWith(plan: change(app.data.plan)));
      navigator.pop();
      final idle = app.data.blocked.isEmpty && (app.selections['blocked'] ?? 0) == 0;
      if (navigator.mounted && idle && app.data.plan.any((p) => p.block)) showNote(navigator.context, t('noApps'));
    });
    _saving = false;
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return AppPage(
      title: t(widget.item == null ? 'addPlan' : 'editPlan'),
      action: widget.item == null
          ? null
          : IconButton(onPressed: _delete, tooltip: t('delete'), color: context.pal.danger, icon: const Icon(Icons.delete_outline_rounded)),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Panel(
            onTap: _pickGoal,
            child: Line(icon: goalIcons[_goal], color: context.pal.good, title: t('goal_$_goal'), trailing: const Chevron()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _title,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: t('planName'), hintText: t('goal_$_goal'), counterText: ''),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _timePanel(t('from'), _start, () => _pickTime(true))),
              const SizedBox(width: 12),
              Expanded(child: _timePanel(t('to'), _end, () => _pickTime(false))),
            ],
          ),
          const SizedBox(height: 22),
          Text(t('repeat'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var d = 1; d <= 7; d++) ...[
                if (d > 1) const SizedBox(width: 6),
                Expanded(child: _dayToggle(d)),
              ],
            ],
          ),
          if (_days.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(t('onceNote', {'date': dayMonth(_once)}), style: TextStyle(fontSize: 14, color: context.pal.muted)),
            ),
          const SizedBox(height: 20),
          SwitchPanel(icon: Icons.lock_rounded, title: t('blockNow'), value: _block, onChanged: (v) => setState(() => _block = v)),
          const SizedBox(height: 12),
          SwitchPanel(
            icon: Icons.notifications_rounded,
            title: t('remindMe'),
            value: _remind,
            onChanged: (v) => setState(() => _remind = v),
          ),
          const SizedBox(height: 28),
          BigButton(t('save'), onPressed: _save),
        ],
      ),
    );
  }

  Widget _timePanel(String label, int minutes, VoidCallback onTap) => Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: context.pal.muted)),
        const SizedBox(height: 4),
        Text(clock(minutes), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      ],
    ),
  );

  Widget _dayToggle(int day) {
    final on = _days.contains(day);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? indigo : context.pal.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: on ? indigo : context.pal.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _days = on ? ({..._days}..remove(day)) : {..._days, day}),
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                weekday(day),
                maxLines: 1,
                style: TextStyle(fontWeight: FontWeight.w600, color: on ? Colors.white : context.pal.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
