import 'package:flutter/material.dart';

import '../models/maintenance_task.dart';
import '../models/task_filter.dart';
import '../viewmodels/task_list_view_model.dart';
import '../widgets/error_banner.dart';
import '../widgets/message_view.dart';
import '../widgets/pullable_message.dart';

class TaskListPage extends StatefulWidget {
  const TaskListPage({super.key, required this.viewModel, this.onTaskTap});

  final TaskListViewModel viewModel;
  final void Function(MaintenanceTask task)? onTaskTap;

  @override
  State<TaskListPage> createState() => _TaskListPageState();
}

class _TaskListPageState extends State<TaskListPage> {
  late final TextEditingController _searchController;
  late final Listenable _listenable;

  TaskListViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: _vm.query);
    _listenable = Listenable.merge([_vm.feed, _vm]);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    _vm.setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _listenable,
          builder: (context, _) {
            final feed = _vm.feed;
            if (!feed.hasLoaded) {
              if (feed.error != null) {
                return MessageView(
                  icon: Icons.cloud_off,
                  title: 'Could not load tasks',
                  message: feed.error!,
                  actionLabel: 'Try again',
                  onAction: feed.retry,
                );
              }
              return const Center(child: CircularProgressIndicator());
            }
            return _buildContent(context);
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final isAvailableTab = _vm.tab == TaskTab.available;
    final visible = _vm.visibleTasks;
    final feed = _vm.feed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text('All tasks',
              style: Theme.of(context).textTheme.headlineMedium),
        ),
        if (feed.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ErrorBanner(message: feed.error!, onRetry: feed.retry),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<TaskTab>(
            segments: [
              ButtonSegment(
                value: TaskTab.available,
                label: Text('Available (${_vm.availableCount})'),
              ),
              ButtonSegment(
                value: TaskTab.mine,
                label: Text('My tasks (${_vm.activeMineCount})'),
              ),
            ],
            selected: {_vm.tab},
            onSelectionChanged: (selection) => _vm.setTab(selection.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchBar(
            controller: _searchController,
            hintText: 'Search by title, venue or ID',
            elevation: const WidgetStatePropertyAll(0),
            onChanged: _vm.setQuery,
            trailing: [
              if (_vm.query.isEmpty)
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
              ? _FilterChipRow<String?>(
                  options: [
                    (null, 'All'),
                    for (final name in _vm.categoryNames) (name, name),
                  ],
                  selected: _vm.category,
                  onSelected: _vm.setCategory,
                )
              : _FilterChipRow<MyTaskFilter>(
                  options: [for (final f in MyTaskFilter.values) (f, f.label)],
                  selected: _vm.myFilter,
                  onSelected: _vm.setMyFilter,
                ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: feed.refresh,
            child: visible.isEmpty
                ? PullableMessage(
                    child: _buildEmpty(isAvailableTab, _vm.hasFilter),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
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
        ),
      ],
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
