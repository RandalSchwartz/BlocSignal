import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../docs_callout.dart';
import '../docs_code_block.dart';
import '../docs_section_link.dart';
import '../docs_toc.dart';

/// End-to-end tutorial walking through a realistic multi-screen Team Tasks
/// Flutter application built with BlocSignal.
class const DocsBuildRealAppPage({super.key}) extends StatelessComponent {
  /// Table of contents headings for the Build a Real App tutorial.
  static const List<TocHeading> headings = [
    TocHeading(
      title: '1. App Architecture & Domain Model',
      anchor: 'app-architecture',
    ),
    TocHeading(
      title: '2. Async Fetch with AsyncState',
      anchor: 'async-fetch-cubit',
    ),
    TocHeading(
      title: '3. Task List Screen & Fine-Grained Selection',
      anchor: 'task-list-screen',
    ),
    TocHeading(
      title: '4. Create-Task Form & Controller Sync',
      anchor: 'create-task-form',
    ),
    TocHeading(
      title: '5. Navigation & One-Shot Side Effects',
      anchor: 'navigation-side-effects',
    ),
    TocHeading(
      title: '6. Testing the Async Cubit',
      anchor: 'testing-async-cubit',
    ),
    TocHeading(title: '7. Where to Go Next', anchor: 'where-to-go-next'),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('🚀 Getting Started')]),
        h1([Component.text('Build a Real App: Team Tasks')]),
        p(classes: 'docs-lead', [
          Component.text(
            'Move beyond counters by building a complete two-screen Team Tasks '
            'Flutter app with async fetching, exhaustive state rendering, '
            'fine-grained computed signals, form validation, cross-route '
            'navigation, one-shot feedback, and fast unit tests.',
          ),
        ]),
      ]),

      // 1. App Architecture & Domain Model
      section(id: 'app-architecture', classes: 'docs-section', [
        h2([Component.text('1. App Architecture & Domain Model')]),
        p([
          Component.text(
            'A real application coordinates asynchronous I/O, derived UI '
            'counters, user input forms, and navigation between screens. Our ',
          ),
          strong([Component.text('Team Tasks')]),
          Component.text(
            ' app splits responsibilities cleanly into four layers:',
          ),
        ]),
        div(classes: 'docs-architecture-card', [
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [Component.text('1. Repository')]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'TaskRepository encapsulates network or database calls behind '
                'an interface for easy faking in tests.',
              ),
            ]),
          ]),
          div(classes: 'docs-arch-arrow', [Component.text('➔')]),
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [Component.text('2. TasksCubit')]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'Manages AsyncState<List<Task>> plus inline computed() counts '
                'for open and completed tasks.',
              ),
            ]),
          ]),
          div(classes: 'docs-arch-arrow', [Component.text('➔')]),
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [
              Component.text('3. AddTaskCubit'),
            ]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'Owns form fields, computed() validation errors, and atomic '
                'submission status on the create screen.',
              ),
            ]),
          ]),
          div(classes: 'docs-arch-arrow', [Component.text('➔')]),
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [Component.text('4. Flutter UI')]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'Subscribes with BlocSignalBuilder, context.select, and '
                'BlocSignalListener for one-shot SnackBars and navigation.',
              ),
            ]),
          ]),
        ]),
        p([
          Component.text('Start with an immutable '),
          code([Component.text('Task')]),
          Component.text(' model (implementing value equality so '),
          apiLink(DocSymbol.blocSignalEmit, label: 'emit()'),
          Component.text(
            ' deduplicates unchanged snapshots accurately) and an abstract ',
          ),
          code([Component.text('TaskRepository')]),
          Component.text(':'),
        ]),
        const DocsCodeBlock(
          title: 'lib/models/task.dart',
          dart313Code: '''
class const Task({
  required final String id,
  required final String title,
  final String notes = '',
  final bool isCompleted = false,
}) {
  Task copyWith({
    String? id,
    String? title,
    String? notes,
    bool? isCompleted,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Task &&
          id == other.id &&
          title == other.title &&
          notes == other.notes &&
          isCompleted == other.isCompleted;

  @override
  int get hashCode => Object.hash(id, title, notes, isCompleted);
}

abstract interface class TaskRepository {
  Future<List<Task>> fetchTasks();
  Future<Task> createTask({required String title, required String notes});
  Future<Task> toggleTask(Task task);
}
''',
          dart35Code: '''
class Task {
  const Task({
    required this.id,
    required this.title,
    this.notes = '',
    this.isCompleted = false,
  });

  final String id;
  final String title;
  final String notes;
  final bool isCompleted;

  Task copyWith({
    String? id,
    String? title,
    String? notes,
    bool? isCompleted,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Task &&
          id == other.id &&
          title == other.title &&
          notes == other.notes &&
          isCompleted == other.isCompleted;

  @override
  int get hashCode => Object.hash(id, title, notes, isCompleted);
}

abstract interface class TaskRepository {
  Future<List<Task>> fetchTasks();
  Future<Task> createTask({required String title, required String notes});
  Future<Task> toggleTask(Task task);
}
''',
        ),
      ]),

      // 2. Async Fetch with AsyncState
      section(id: 'async-fetch-cubit', classes: 'docs-section', [
        h2([Component.text('2. Async Fetch with AsyncState')]),
        p([
          Component.text(
            'Instead of hand-rolling boilerplate loading/error/data classes for '
            'every endpoint, pair ',
          ),
          apiLink(DocSymbol.cubitSignal),
          Component.text(' with '),
          code([Component.text('AsyncState<List<Task>>')]),
          Component.text(' from '),
          code([Component.text('package:signals_core/signals_core.dart')]),
          Component.text('. '),
          code([Component.text('AsyncState')]),
          Component.text(' is a sealed hierarchy with '),
          code([Component.text('AsyncLoading')]),
          Component.text(', '),
          code([Component.text('AsyncData')]),
          Component.text(', and '),
          code([Component.text('AsyncError')]),
          Component.text(
            '—giving you exhaustive Dart 3 pattern matching out of the box.',
          ),
        ]),
        p([
          Component.text('Declare derived slices such as '),
          code([Component.text('remainingCount')]),
          Component.text(' and '),
          code([Component.text('completedCount')]),
          Component.text(' as inline '),
          code([Component.text('late final computed(...)')]),
          Component.text(
            ' fields. They recalculate synchronously in 0ms whenever ',
          ),
          apiLink(DocSymbol.blocSignalState),
          Component.text(
            ' emits a new snapshot, without storing shadow fields outside your '
            'canonical state.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/cubits/tasks_cubit.dart',
          dart313Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';

import '../models/task.dart';

class TasksCubit(final TaskRepository _repository)
    extends CubitSignal<AsyncState<List<Task>>> {
  this : super(initialState: const AsyncLoading<List<Task>>());

  /// Derived reactive count of incomplete tasks.
  late final remainingCount = computed(() {
    final tasks = state().value;
    if (tasks == null) return 0;
    return tasks.where((task) => !task.isCompleted).length;
  });

  /// Derived reactive count of completed tasks.
  late final completedCount = computed(() {
    final tasks = state().value;
    if (tasks == null) return 0;
    return tasks.where((task) => task.isCompleted).length;
  });

  /// Loads all tasks from the repository.
  Future<void> loadTasks() async {
    emit(const AsyncLoading<List<Task>>());
    try {
      final tasks = await _repository.fetchTasks();
      if (isClosed) return;
      emit(AsyncData<List<Task>>(List<Task>.unmodifiable(tasks)));
    } on Exception catch (error, stackTrace) {
      if (isClosed) return;
      emit(AsyncError<List<Task>>(error, stackTrace));
    }
  }

  /// Toggles completion for a single task and updates the list atomically.
  Future<void> toggleTask(String taskId) async {
    final currentTasks = value.value;
    if (currentTasks == null) return;

    final index = currentTasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;

    try {
      final updated = await _repository.toggleTask(currentTasks[index]);
      if (isClosed) return;

      final latestTasks = value.value;
      if (latestTasks == null) return;

      final latestIndex = latestTasks.indexWhere((task) => task.id == taskId);
      if (latestIndex == -1) return;

      final nextTasks = List<Task>.of(latestTasks)..[latestIndex] = updated;
      emit(AsyncData<List<Task>>(List<Task>.unmodifiable(nextTasks)));
    } on Exception catch (error, stackTrace) {
      if (isClosed) return;
      emit(AsyncError<List<Task>>(error, stackTrace));
    }
  }

  /// Appends a newly created task to the loaded list without a full refetch.
  void insertTask(Task task) {
    final currentTasks = value.value ?? const <Task>[];
    emit(AsyncData<List<Task>>(List<Task>.unmodifiable([task, ...currentTasks])));
  }
}
''',
          dart35Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';

import '../models/task.dart';

class TasksCubit extends CubitSignal<AsyncState<List<Task>>> {
  TasksCubit(this._repository)
      : super(initialState: const AsyncLoading<List<Task>>());

  final TaskRepository _repository;

  /// Derived reactive count of incomplete tasks.
  late final remainingCount = computed(() {
    final tasks = state().value;
    if (tasks == null) return 0;
    return tasks.where((task) => !task.isCompleted).length;
  });

  /// Derived reactive count of completed tasks.
  late final completedCount = computed(() {
    final tasks = state().value;
    if (tasks == null) return 0;
    return tasks.where((task) => task.isCompleted).length;
  });

  /// Loads all tasks from the repository.
  Future<void> loadTasks() async {
    emit(const AsyncLoading<List<Task>>());
    try {
      final tasks = await _repository.fetchTasks();
      if (isClosed) return;
      emit(AsyncData<List<Task>>(List<Task>.unmodifiable(tasks)));
    } on Exception catch (error, stackTrace) {
      if (isClosed) return;
      emit(AsyncError<List<Task>>(error, stackTrace));
    }
  }

  /// Toggles completion for a single task and updates the list atomically.
  Future<void> toggleTask(String taskId) async {
    final currentTasks = value.value;
    if (currentTasks == null) return;

    final index = currentTasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;

    try {
      final updated = await _repository.toggleTask(currentTasks[index]);
      if (isClosed) return;

      final latestTasks = value.value;
      if (latestTasks == null) return;

      final latestIndex = latestTasks.indexWhere((task) => task.id == taskId);
      if (latestIndex == -1) return;

      final nextTasks = List<Task>.of(latestTasks)..[latestIndex] = updated;
      emit(AsyncData<List<Task>>(List<Task>.unmodifiable(nextTasks)));
    } on Exception catch (error, stackTrace) {
      if (isClosed) return;
      emit(AsyncError<List<Task>>(error, stackTrace));
    }
  }

  /// Appends a newly created task to the loaded list without a full refetch.
  void insertTask(Task task) {
    final currentTasks = value.value ?? const <Task>[];
    emit(AsyncData<List<Task>>(List<Task>.unmodifiable([task, ...currentTasks])));
  }
}
''',
        ),
        DocsCallout(
          type: CalloutType.warning,
          title: 'Keep Constructors Pure (Avoid Lazy Provider Startup Traps)',
          children: [
            p([
              Component.text('Notice that '),
              code([Component.text('TasksCubit')]),
              Component.text(' does '),
              strong([Component.text('not')]),
              Component.text(' call '),
              code([Component.text('loadTasks()')]),
              Component.text(' inside its constructor. Because '),
              apiLink(DocSymbol.blocSignalProvider),
              Component.text(' defaults to '),
              code([Component.text('lazy: true')]),
              Component.text(
                ', startup I/O hidden inside a constructor will not run until a '
                'descendant reads the container—and it makes unit tests harder '
                'to control. Trigger ',
              ),
              code([Component.text('loadTasks()')]),
              Component.text(' explicitly with '),
              code([Component.text('lazy: false')]),
              Component.text(
                ' on the provider or from a widget lifecycle boundary such as ',
              ),
              code([Component.text('initState')]),
              Component.text('.'),
            ]),
          ],
        ),
      ]),

      // 3. Task List Screen & Fine-Grained Selection
      section(id: 'task-list-screen', classes: 'docs-section', [
        h2([Component.text('3. Task List Screen & Fine-Grained Selection')]),
        p([
          Component.text('On the main screen, mount '),
          code([Component.text('TasksCubit')]),
          Component.text(' with '),
          apiLink(DocSymbol.blocSignalProvider),
          Component.text(' (setting '),
          code([Component.text('lazy: false')]),
          Component.text(
            ' so the initial fetch begins immediately on mount). Use ',
          ),
          apiLink(DocSymbol.contextSelect, label: 'context.select<B, R>()'),
          Component.text(' for the app bar badge so it rebuilds only when '),
          code([Component.text('remainingCount')]),
          Component.text(' changes, and '),
          apiLink(DocSymbol.blocSignalBuilder),
          Component.text(' with an exhaustive Dart 3 '),
          code([Component.text('switch (state)')]),
          Component.text(
            ' to render loading, error (with a Retry button), empty, and '
            'populated list views.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/screens/tasks_screen.dart',
          dart313Code: '''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';
import 'package:signals_core/signals_core.dart';

import '../cubits/tasks_cubit.dart';
import '../models/task.dart';
import 'add_task_screen.dart';

class const TasksPage({
  required final TaskRepository repository,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider<TasksCubit>(
      lazy: false,
      create: (_) => TasksCubit(repository)..loadTasks(),
      child: TasksView(repository: repository),
    );
  }
}

class const TasksView({
  required final TaskRepository repository,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team Tasks'),
        actions: const [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: _RemainingBadge()),
          ),
        ],
      ),
      body: BlocSignalBuilder<TasksCubit, AsyncState<List<Task>>>(
        builder: (context, state) {
          return switch (state) {
            AsyncLoading() => const Center(child: CircularProgressIndicator()),
            AsyncError(:final error) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Failed to load tasks: \$error'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.read<TasksCubit>().loadTasks(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            AsyncData(:final value) when value.isEmpty => const Center(
              child: Text('No tasks yet. Tap + to create your first task.'),
            ),
            AsyncData(:final value) => RefreshIndicator(
              onRefresh: () => context.read<TasksCubit>().loadTasks(),
              child: ListView.builder(
                itemCount: value.length,
                itemBuilder: (context, index) {
                  final task = value[index];
                  return CheckboxListTile(
                    value: task.isCompleted,
                    title: Text(task.title),
                    subtitle: task.notes.isEmpty ? null : Text(task.notes),
                    onChanged: (_) =>
                        context.read<TasksCubit>().toggleTask(task.id),
                  );
                },
              ),
            ),
          };
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final tasksCubit = context.read<TasksCubit>();
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => BlocSignalProvider<TasksCubit>.value(
                value: tasksCubit,
                child: AddTaskPage(repository: repository),
              ),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('New Task'),
      ),
    );
  }
}

class const _RemainingBadge({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Rebuilds ONLY when remainingCount changes.
    final remaining = context.select<TasksCubit, int>(
      (cubit) => cubit.remainingCount.value,
    );
    return Chip(label: Text('\$remaining open'));
  }
}
''',
          dart35Code: '''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';
import 'package:signals_core/signals_core.dart';

import '../cubits/tasks_cubit.dart';
import '../models/task.dart';
import 'add_task_screen.dart';

class TasksPage extends StatelessWidget {
  const TasksPage({required this.repository, super.key});

  final TaskRepository repository;

  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider<TasksCubit>(
      lazy: false,
      create: (_) => TasksCubit(repository)..loadTasks(),
      child: TasksView(repository: repository),
    );
  }
}

class TasksView extends StatelessWidget {
  const TasksView({required this.repository, super.key});

  final TaskRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team Tasks'),
        actions: const [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: _RemainingBadge()),
          ),
        ],
      ),
      body: BlocSignalBuilder<TasksCubit, AsyncState<List<Task>>>(
        builder: (context, state) {
          return switch (state) {
            AsyncLoading() => const Center(child: CircularProgressIndicator()),
            AsyncError(:final error) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Failed to load tasks: \$error'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.read<TasksCubit>().loadTasks(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            AsyncData(:final value) when value.isEmpty => const Center(
              child: Text('No tasks yet. Tap + to create your first task.'),
            ),
            AsyncData(:final value) => RefreshIndicator(
              onRefresh: () => context.read<TasksCubit>().loadTasks(),
              child: ListView.builder(
                itemCount: value.length,
                itemBuilder: (context, index) {
                  final task = value[index];
                  return CheckboxListTile(
                    value: task.isCompleted,
                    title: Text(task.title),
                    subtitle: task.notes.isEmpty ? null : Text(task.notes),
                    onChanged: (_) =>
                        context.read<TasksCubit>().toggleTask(task.id),
                  );
                },
              ),
            ),
          };
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final tasksCubit = context.read<TasksCubit>();
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => BlocSignalProvider<TasksCubit>.value(
                value: tasksCubit,
                child: AddTaskPage(repository: repository),
              ),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('New Task'),
      ),
    );
  }
}

class _RemainingBadge extends StatelessWidget {
  const _RemainingBadge();

  @override
  Widget build(BuildContext context) {
    // Rebuilds ONLY when remainingCount changes.
    final remaining = context.select<TasksCubit, int>(
      (cubit) => cubit.remainingCount.value,
    );
    return Chip(label: Text('\$remaining open'));
  }
}
''',
        ),
        DocsCallout(
          type: CalloutType.tip,
          title: 'Always Use context.read / context.select — Not context.watch',
          children: [
            p([
              Component.text('In '),
              code([Component.text('bloc_signals_flutter')]),
              Component.text(', '),
              apiLink(DocSymbol.contextWatch, label: 'context.watch<T>()'),
              Component.text(
                ' only listens for the provider swapping in a different '
                'container instance. Use ',
              ),
              apiLink(DocSymbol.contextSelect, label: 'context.select<B, R>()'),
              Component.text(' or '),
              apiLink(DocSymbol.blocSignalBuilder),
              Component.text(' to react to emitted states, and '),
              apiLink(DocSymbol.contextRead, label: 'context.read<T>()'),
              Component.text(' inside button callbacks.'),
            ]),
          ],
        ),
      ]),

      // 4. Create-Task Form & Controller Sync
      section(id: 'create-task-form', classes: 'docs-section', [
        h2([Component.text('4. Create-Task Form & Controller Sync')]),
        p([
          Component.text('A dedicated '),
          code([Component.text('AddTaskCubit')]),
          Component.text(
            ' keeps form validation and submission state cleanly isolated from '
            'the task list. Store all canonical inputs and the sealed ',
          ),
          code([Component.text('AddTaskStatus')]),
          Component.text(' inside '),
          code([Component.text('AddTaskState')]),
          Component.text(', and derive validation rules with inline '),
          code([Component.text('late final computed(...)')]),
          Component.text(
            ' properties so the submit button enables or disables on the exact '
            'same frame the user types.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/cubits/add_task_cubit.dart',
          dart313Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';

import '../models/task.dart';

sealed class AddTaskStatus {
  const AddTaskStatus();
}

final class AddTaskIdle extends AddTaskStatus {
  const AddTaskIdle();
}

final class AddTaskSubmitting extends AddTaskStatus {
  const AddTaskSubmitting();
}

final class AddTaskSuccess(final Task task) extends AddTaskStatus;

final class AddTaskFailure(final String message) extends AddTaskStatus;

class const AddTaskState({
  final String title = '',
  final String notes = '',
  final AddTaskStatus status = const AddTaskIdle(),
}) {
  AddTaskState copyWith({
    String? title,
    String? notes,
    AddTaskStatus? status,
  }) {
    return AddTaskState(
      title: title ?? this.title,
      notes: notes ?? this.notes,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AddTaskState &&
          title == other.title &&
          notes == other.notes &&
          status == other.status;

  @override
  int get hashCode => Object.hash(title, notes, status);
}

class AddTaskCubit(final TaskRepository _repository)
    extends CubitSignal<AddTaskState> {
  this : super(initialState: const AddTaskState());

  /// Validation error for the title input, or null when pristine or valid.
  late final titleError = computed<String?>(() {
    final raw = state().title;
    if (raw.isEmpty) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Title is required';
    if (trimmed.length < 3) return 'Title must be at least 3 characters';
    return null;
  });

  /// True when the form is valid and not currently submitting.
  late final canSubmit = computed<bool>(() {
    return state().title.trim().isNotEmpty &&
        titleError.value == null &&
        state().status is! AddTaskSubmitting;
  });

  void updateTitle(String title) {
    emit(value.copyWith(title: title, status: const AddTaskIdle()));
  }

  void updateNotes(String notes) {
    emit(value.copyWith(notes: notes, status: const AddTaskIdle()));
  }

  Future<void> submit() async {
    if (!canSubmit.value) return;
    emit(value.copyWith(status: const AddTaskSubmitting()));

    try {
      final created = await _repository.createTask(
        title: value.title.trim(),
        notes: value.notes.trim(),
      );
      if (isClosed) return;
      emit(value.copyWith(status: AddTaskSuccess(created)));
    } on Exception catch (error) {
      if (isClosed) return;
      emit(value.copyWith(status: AddTaskFailure(error.toString())));
    }
  }
}
''',
          dart35Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';

import '../models/task.dart';

sealed class AddTaskStatus {
  const AddTaskStatus();
}

final class AddTaskIdle extends AddTaskStatus {
  const AddTaskIdle();
}

final class AddTaskSubmitting extends AddTaskStatus {
  const AddTaskSubmitting();
}

final class AddTaskSuccess extends AddTaskStatus {
  const AddTaskSuccess(this.task);
  final Task task;
}

final class AddTaskFailure extends AddTaskStatus {
  const AddTaskFailure(this.message);
  final String message;
}

class AddTaskState {
  const AddTaskState({
    this.title = '',
    this.notes = '',
    this.status = const AddTaskIdle(),
  });

  final String title;
  final String notes;
  final AddTaskStatus status;

  AddTaskState copyWith({
    String? title,
    String? notes,
    AddTaskStatus? status,
  }) {
    return AddTaskState(
      title: title ?? this.title,
      notes: notes ?? this.notes,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AddTaskState &&
          title == other.title &&
          notes == other.notes &&
          status == other.status;

  @override
  int get hashCode => Object.hash(title, notes, status);
}

class AddTaskCubit extends CubitSignal<AddTaskState> {
  AddTaskCubit(this._repository) : super(initialState: const AddTaskState());

  final TaskRepository _repository;

  /// Validation error for the title input, or null when pristine or valid.
  late final titleError = computed<String?>(() {
    final raw = state().title;
    if (raw.isEmpty) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Title is required';
    if (trimmed.length < 3) return 'Title must be at least 3 characters';
    return null;
  });

  /// True when the form is valid and not currently submitting.
  late final canSubmit = computed<bool>(() {
    return state().title.trim().isNotEmpty &&
        titleError.value == null &&
        state().status is! AddTaskSubmitting;
  });

  void updateTitle(String title) {
    emit(value.copyWith(title: title, status: const AddTaskIdle()));
  }

  void updateNotes(String notes) {
    emit(value.copyWith(notes: notes, status: const AddTaskIdle()));
  }

  Future<void> submit() async {
    if (!canSubmit.value) return;
    emit(value.copyWith(status: const AddTaskSubmitting()));

    try {
      final created = await _repository.createTask(
        title: value.title.trim(),
        notes: value.notes.trim(),
      );
      if (isClosed) return;
      emit(value.copyWith(status: AddTaskSuccess(created)));
    } on Exception catch (error) {
      if (isClosed) return;
      emit(value.copyWith(status: AddTaskFailure(error.toString())));
    }
  }
}
''',
        ),
        p([
          Component.text('When pairing '),
          code([Component.text('TextEditingController')]),
          Component.text(
            ' instances with a cubit, create and dispose the controllers in a ',
          ),
          code([Component.text('StatefulWidget')]),
          Component.text(' and forward edits via '),
          code([Component.text('onChanged')]),
          Component.text('. Never mutate cubit state inside '),
          code([Component.text('build()')]),
          Component.text(
            ', and never overwrite controller text unless the cubit value '
            'diverges from ',
          ),
          code([Component.text('controller.text')]),
          Component.text(' (for example on a programmatic form reset).'),
        ]),
      ]),

      // 5. Navigation & One-Shot Side Effects
      section(id: 'navigation-side-effects', classes: 'docs-section', [
        h2([Component.text('5. Navigation & One-Shot Side Effects')]),
        p([
          Component.text('When pushing '),
          code([Component.text('AddTaskPage')]),
          Component.text(' with '),
          code([Component.text('Navigator.of(context).push')]),
          Component.text(', the new route lives directly under the '),
          code([Component.text('Navigator')]),
          Component.text('—not under '),
          code([Component.text('TasksPage')]),
          Component.text('. Wrapping the destination route in '),
          apiLink(
            DocSymbol.blocSignalProvider,
            label: 'BlocSignalProvider<TasksCubit>.value',
          ),
          Component.text(' shares the existing '),
          code([Component.text('TasksCubit')]),
          Component.text(
            ' without taking ownership or closing it when the user pops back.',
          ),
        ]),
        p([
          Component.text('Inside '),
          code([Component.text('AddTaskView')]),
          Component.text(', wrap the scaffold in '),
          apiLink(DocSymbol.blocSignalListener),
          Component.text(' with '),
          code([Component.text('listenWhen')]),
          Component.text(
            ' so one-shot actions (inserting the created task into ',
          ),
          code([Component.text('TasksCubit')]),
          Component.text(', showing a '),
          code([Component.text('SnackBar')]),
          Component.text(', and calling '),
          code([Component.text('Navigator.pop')]),
          Component.text(
            ') run exactly once per status transition without triggering '
            'unnecessary widget rebuilds.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/screens/add_task_screen.dart',
          dart313Code: '''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';

import '../cubits/add_task_cubit.dart';
import '../cubits/tasks_cubit.dart';
import '../models/task.dart';

class const AddTaskPage({
  required final TaskRepository repository,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider<AddTaskCubit>(
      create: (_) => AddTaskCubit(repository),
      child: const AddTaskView(),
    );
  }
}

class const AddTaskView({super.key}) extends StatefulWidget {
  @override
  State<AddTaskView> createState() => _AddTaskViewState();
}

class _AddTaskViewState extends State<AddTaskView> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleError = context.select<AddTaskCubit, String?>(
      (cubit) => cubit.titleError.value,
    );
    final canSubmit = context.select<AddTaskCubit, bool>(
      (cubit) => cubit.canSubmit.value,
    );
    final isSubmitting = context.select<AddTaskCubit, bool>(
      (cubit) => cubit.value.status is AddTaskSubmitting,
    );

    return BlocSignalListener<AddTaskCubit, AddTaskState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        switch (state.status) {
          case AddTaskSuccess(:final task):
            context.read<TasksCubit>().insertTask(task);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Created "\${task.title}"')),
            );
            Navigator.of(context).pop();
          case AddTaskFailure(:final message):
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not create task: \$message')),
            );
          case AddTaskIdle() || AddTaskSubmitting():
            break;
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('New Task')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Title',
                  errorText: titleError,
                ),
                onChanged: (value) =>
                    context.read<AddTaskCubit>().updateTitle(value),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes'),
                onChanged: (value) =>
                    context.read<AddTaskCubit>().updateNotes(value),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: canSubmit
                    ? () => context.read<AddTaskCubit>().submit()
                    : null,
                child: isSubmitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create Task'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
''',
          dart35Code: '''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';

import '../cubits/add_task_cubit.dart';
import '../cubits/tasks_cubit.dart';
import '../models/task.dart';

class AddTaskPage extends StatelessWidget {
  const AddTaskPage({required this.repository, super.key});

  final TaskRepository repository;

  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider<AddTaskCubit>(
      create: (_) => AddTaskCubit(repository),
      child: const AddTaskView(),
    );
  }
}

class AddTaskView extends StatefulWidget {
  const AddTaskView({super.key});

  @override
  State<AddTaskView> createState() => _AddTaskViewState();
}

class _AddTaskViewState extends State<AddTaskView> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleError = context.select<AddTaskCubit, String?>(
      (cubit) => cubit.titleError.value,
    );
    final canSubmit = context.select<AddTaskCubit, bool>(
      (cubit) => cubit.canSubmit.value,
    );
    final isSubmitting = context.select<AddTaskCubit, bool>(
      (cubit) => cubit.value.status is AddTaskSubmitting,
    );

    return BlocSignalListener<AddTaskCubit, AddTaskState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        switch (state.status) {
          case AddTaskSuccess(:final task):
            context.read<TasksCubit>().insertTask(task);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Created "\${task.title}"')),
            );
            Navigator.of(context).pop();
          case AddTaskFailure(:final message):
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not create task: \$message')),
            );
          case AddTaskIdle() || AddTaskSubmitting():
            break;
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('New Task')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Title',
                  errorText: titleError,
                ),
                onChanged: (value) =>
                    context.read<AddTaskCubit>().updateTitle(value),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes'),
                onChanged: (value) =>
                    context.read<AddTaskCubit>().updateNotes(value),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: canSubmit
                    ? () => context.read<AddTaskCubit>().submit()
                    : null,
                child: isSubmitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create Task'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
''',
        ),
      ]),

      // 6. Testing the Async Cubit
      section(id: 'testing-async-cubit', classes: 'docs-section', [
        h2([Component.text('6. Testing the Async Cubit')]),
        p([
          Component.text('Because '),
          code([Component.text('TasksCubit')]),
          Component.text(' keeps its constructor pure and depends on the '),
          code([Component.text('TaskRepository')]),
          Component.text(
            ' interface, you can test both success and failure transitions '
            'deterministically with ',
          ),
          apiLink(DocSymbol.blocSignalTest),
          Component.text('—no timers or artificial '),
          code([Component.text('Future.delayed')]),
          Component.text(' polling required. Notice that when '),
          code([Component.text('initialState')]),
          Component.text(' is already '),
          code([Component.text('AsyncLoading')]),
          Component.text(', calling '),
          code([Component.text('loadTasks()')]),
          Component.text(
            ' deduplicates the duplicate loading emission and records the '
            'settled ',
          ),
          code([Component.text('AsyncData')]),
          Component.text(' or '),
          code([Component.text('AsyncError')]),
          Component.text(' state immediately.'),
        ]),
        const DocsCodeBlock(
          title: 'test/tasks_cubit_test.dart',
          dart313Code: '''
import 'package:bloc_signals_test/bloc_signals_test.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

import 'package:team_tasks/cubits/tasks_cubit.dart';
import 'package:team_tasks/models/task.dart';

class FakeTaskRepository({
  final List<Task> tasks = const [],
  final Object? error,
}) implements TaskRepository {
  @override
  Future<List<Task>> fetchTasks() async {
    if (error != null) throw error!;
    return tasks;
  }

  @override
  Future<Task> createTask({required String title, required String notes}) async {
    if (error != null) throw error!;
    return Task(id: 'new-1', title: title, notes: notes);
  }

  @override
  Future<Task> toggleTask(Task task) async {
    if (error != null) throw error!;
    return task.copyWith(isCompleted: !task.isCompleted);
  }
}

void main() {
  const sampleTasks = [
    Task(id: '1', title: 'Write release notes'),
    Task(id: '2', title: 'Review PR', isCompleted: true),
  ];

  group('TasksCubit', () {
    blocSignalTest<TasksCubit, AsyncState<List<Task>>>(
      'emits AsyncData and updates computed counts when loadTasks succeeds',
      build: () => TasksCubit(FakeTaskRepository(tasks: sampleTasks)),
      act: (cubit) => cubit.loadTasks(),
      expect: () => [
        isA<AsyncData<List<Task>>>().having(
          (s) => s.value,
          'tasks',
          equals(sampleTasks),
        ),
      ],
      verify: (cubit) {
        expect(cubit.remainingCount.value, equals(1));
        expect(cubit.completedCount.value, equals(1));
      },
    );

    blocSignalTest<TasksCubit, AsyncState<List<Task>>>(
      'emits AsyncLoading then AsyncData when refreshing from loaded state',
      build: () => TasksCubit(FakeTaskRepository(tasks: sampleTasks)),
      seed: () => const AsyncData<List<Task>>([]),
      act: (cubit) => cubit.loadTasks(),
      expect: () => [
        isA<AsyncLoading<List<Task>>>(),
        isA<AsyncData<List<Task>>>().having(
          (s) => s.value.length,
          'length',
          equals(2),
        ),
      ],
    );

    blocSignalTest<TasksCubit, AsyncState<List<Task>>>(
      'emits AsyncError when repository throws',
      build: () => TasksCubit(
        FakeTaskRepository(error: Exception('offline')),
      ),
      act: (cubit) => cubit.loadTasks(),
      expect: () => [
        isA<AsyncError<List<Task>>>().having(
          (s) => s.error.toString(),
          'error',
          contains('offline'),
        ),
      ],
    );
  });
}
''',
          dart35Code: '''
import 'package:bloc_signals_test/bloc_signals_test.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

import 'package:team_tasks/cubits/tasks_cubit.dart';
import 'package:team_tasks/models/task.dart';

class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository({this.tasks = const [], this.error});

  final List<Task> tasks;
  final Object? error;

  @override
  Future<List<Task>> fetchTasks() async {
    if (error != null) throw error!;
    return tasks;
  }

  @override
  Future<Task> createTask({required String title, required String notes}) async {
    if (error != null) throw error!;
    return Task(id: 'new-1', title: title, notes: notes);
  }

  @override
  Future<Task> toggleTask(Task task) async {
    if (error != null) throw error!;
    return task.copyWith(isCompleted: !task.isCompleted);
  }
}

void main() {
  const sampleTasks = [
    Task(id: '1', title: 'Write release notes'),
    Task(id: '2', title: 'Review PR', isCompleted: true),
  ];

  group('TasksCubit', () {
    blocSignalTest<TasksCubit, AsyncState<List<Task>>>(
      'emits AsyncData and updates computed counts when loadTasks succeeds',
      build: () => TasksCubit(FakeTaskRepository(tasks: sampleTasks)),
      act: (cubit) => cubit.loadTasks(),
      expect: () => [
        isA<AsyncData<List<Task>>>().having(
          (s) => s.value,
          'tasks',
          equals(sampleTasks),
        ),
      ],
      verify: (cubit) {
        expect(cubit.remainingCount.value, equals(1));
        expect(cubit.completedCount.value, equals(1));
      },
    );

    blocSignalTest<TasksCubit, AsyncState<List<Task>>>(
      'emits AsyncLoading then AsyncData when refreshing from loaded state',
      build: () => TasksCubit(FakeTaskRepository(tasks: sampleTasks)),
      seed: () => const AsyncData<List<Task>>([]),
      act: (cubit) => cubit.loadTasks(),
      expect: () => [
        isA<AsyncLoading<List<Task>>>(),
        isA<AsyncData<List<Task>>>().having(
          (s) => s.value.length,
          'length',
          equals(2),
        ),
      ],
    );

    blocSignalTest<TasksCubit, AsyncState<List<Task>>>(
      'emits AsyncError when repository throws',
      build: () => TasksCubit(
        FakeTaskRepository(error: Exception('offline')),
      ),
      act: (cubit) => cubit.loadTasks(),
      expect: () => [
        isA<AsyncError<List<Task>>>().having(
          (s) => s.error.toString(),
          'error',
          contains('offline'),
        ),
      ],
    );
  });
}
''',
        ),
      ]),

      // 7. Where to Go Next
      section(id: 'where-to-go-next', classes: 'docs-section', [
        h2([Component.text('7. Where to Go Next')]),
        p([
          Component.text(
            'Each pattern in Team Tasks scales cleanly as your application '
            'grows. Dive deeper into dedicated architecture recipes and '
            'testing guides:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            const DocsSectionLink(
              sectionId: 'recipe-fine-grained-signals',
              label: 'Escaping Coarse BLoC Rebuilds with Fine-Grained Signals',
            ),
            Component.text(
              ' — preserve dropdowns, filters, and scroll state during '
              'background refreshes.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'recipe-form-validation',
              label: 'Form Validation',
            ),
            Component.text(
              ' — compose multi-field validation graphs with computed signals.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'recipe-controllers',
              label: 'Coordinating Controllers',
            ),
            Component.text(
              ' — sync TextEditingControllers bidirectionally without '
              'build-phase mutation loops.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'recipe-one-shot',
              label: 'One-Shot UI Side Effects',
            ),
            Component.text(
              ' — trigger SnackBars, dialogs, and route transitions cleanly '
              'with BlocSignalListener.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'recipe-caching',
              label: 'API Caching & TTL Expiration',
            ),
            Component.text(
              ' — add stale-while-revalidate caching and background refresh '
              'policies.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'recipe-batching',
              label: 'Batching & Atomic Transactions',
            ),
            Component.text(
              ' — coordinate multi-signal updates into a single frame.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'testing-guide',
              label: 'Declarative Testing with blocSignalTest',
            ),
            Component.text(
              ' — cover observer scoping, lifecycle verification, and widget '
              'testing.',
            ),
          ]),
        ]),
      ]),
    ]);
  }
}
