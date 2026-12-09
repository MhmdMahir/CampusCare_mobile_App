import 'package:flutter/material.dart';

import '../models/maintenance_task.dart';
import '../models/task_filter.dart';
import '../services/task_service.dart';
import '../widgets/message_view.dart';

class TaskListPage extends StatefulWidget {
  const TaskListPage({
    super.key,
    required this.userId,
    required this.taskService,
    required this.tab,
    this.onTaskTap,
  });

  final String userId;
  final TaskService taskService;
  final ValueNotifier<TaskTab> tab;
  final void Function(MaintenanceTask task)? onTaskTap;

  @override
  State<TaskListPage> createState() => _TaskListPageState();
}

class _TaskListPageState extends State<TaskListPage> {
  late final Stream<List<MaintenanceTask>> _tasksStream;
  late final Future<List<String>> _categoriesFuture;
  final _searchController = TextEditingController();

  String _query = '';
  String? _category;
  MyTaskFilter _myFilter = MyTaskFilter.all;

  @override
  void initState() {
    super.initState();
    _tasksStream = widget.taskService.watchWorkerTasks(widget.userId);
    _categoriesFuture = widget.taskService.fetchCategoryNames();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<MaintenanceTask>>(
          stream: _tasksStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return MessageView(
                icon: Icons.cloud_off,
                title: 'Could not load tasks',
                message: '${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ValueListenableBuilder<TaskTab>(
              valueListenable: widget.tab,
              builder: (context, tab, _) =>
                  _buildContent(context, snapshot.data!, tab),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    List<MaintenanceTask> tasks,
    TaskTab tab,
  ) {
    final isAvailableTab = tab == TaskTab.available;
    final availableCount = TaskFilters.available(tasks).length;
    final activeMineCount = TaskFilters.mine(tasks, userId: widget.userId)
        .where((t) => t.status != TaskStatus.completed)
        .length;

    final visible = isAvailableTab
        ? TaskFilters.available(tasks, query: _query, category: _category)
        : TaskFilters.mine(
            tasks,
            userId: widget.userId,
            query: _query,
            filter: _myFilter,
          );

    final hasFilter = _query.trim().isNotEmpty ||
        (isAvailableTab ? _category != null : _myFilter != MyTaskFilter.all);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text('All tasks',
              style: Theme.of(context).textTheme.headlineMedium),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<TaskTab>(
            segments: [
              ButtonSegment(
                value: TaskTab.available,
                label: Text('Available ($availableCount)'),
              ),
              ButtonSegment(
                value: TaskTab.mine,
                label: Text('My tasks ($activeMineCount)'),
              ),
            ],
            selected: {tab},
            onSelectionChanged: (selection) =>
                widget.tab.value = selection.first,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchBar(
            controller: _searchController,
            hintText: 'Search task',
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (value) => setState(() => _query = value),
            trailing: [
              if (_query.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.search),
                )
              else
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: isAvailableTab
              ? _buildCategoryChips(tasks)
              : _FilterChipRow<MyTaskFilter>(
                  options: [for (final f in MyTaskFilter.values) (f, f.label)],
                  selected: _myFilter,
                  onSelected: (value) => setState(() => _myFilter = value),
                ),
        ),
        Expanded(
          child: visible.isEmpty
              ? _buildEmpty(isAvailableTab, hasFilter)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) => _TaskRow(
                    task: visible[index],
                    showPriority: isAvailableTab,
                    onTap: widget.onTaskTap,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCategoryChips(List<MaintenanceTask> tasks) {
    return FutureBuilder<List<String>>(
      future: _categoriesFuture,
      builder: (context, snapshot) {
        final names = snapshot.data ??
            (tasks
                .map((t) => t.categoryName)
                .where((name) => name.isNotEmpty)
                .toSet()
                .toList()
              ..sort());
        return _FilterChipRow<String?>(
          options: [
            (null, 'All'),
            for (final name in names) (name, name),
          ],
          selected: _category,
          onSelected: (value) => setState(() => _category = value),
        );
      },
    );
  }

  Widget _buildEmpty(bool isAvailableTab, bool hasFilter) {
    if (hasFilter) {
      return const MessageView(
        icon: Icons.search_off,
        title: 'No matching tasks',
        message: 'Try a different search or filter.',
      );
    }
    if (isAvailableTab) {
      return const MessageView(
        icon: Icons.done_all,
        title: 'All caught up!',
        message:
            'New tasks will show up here when the admin approves a report.',
      );
    }
    return const MessageView(
      icon: Icons.assignment_outlined,
      title: 'No tasks yet',
      message: 'Claim a task from Available to get started.',
    );
  }
}

class _FilterChipRow<T> extends StatelessWidget {
  const _FilterChipRow({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, label) in options)
          FilterChip(
            label: Text(label),
            selected: value == selected,
            onSelected: (_) => onSelected(value),
          ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.showPriority,
    this.onTap,
  });

  final MaintenanceTask task;
  final bool showPriority;
  final void Function(MaintenanceTask task)? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final errorColor = theme.colorScheme.error;
    final overdue = task.isOverdue;

    final trailingText =
        showPriority ? task.priorityLabel : TaskStatus.label(task.status);
    final trailingColor =
        !showPriority && task.status == TaskStatus.overdue ? errorColor : null;
    final subtitle = [task.venueName, task.categoryName]
        .where((part) => part.isNotEmpty)
        .join(' · ');

    return InkWell(
      onTap: onTap == null ? null : () => onTap!(task),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${task.shortId} - ${task.title}',
                    style: textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  trailingText,
                  style: textTheme.labelLarge?.copyWith(color: trailingColor),
                ),
                if (overdue && task.status != TaskStatus.overdue)
                  Text(
                    'Overdue',
                    style: textTheme.labelMedium?.copyWith(color: errorColor),
                  ),
              ],
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
