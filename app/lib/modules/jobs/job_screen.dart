import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/grouped.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';

/// The job page (being built): the job and its stage.
class JobScreen extends ConsumerWidget {
  const JobScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(jobDetailProvider(id));
    Future<void> refresh() async {
      ref.invalidate(jobDetailProvider(id));
      try {
        await ref.read(jobDetailProvider(id).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.valueOrNull?.job.customerName ?? 'Job'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: refresh)],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: detail.when(
          loading: () => const LoadingList('Opening the job'),
          error: (e, _) => ListView(children: [
            Note(icon: Icons.wifi_off_rounded, text: 'The job did not load. ${JobsRepository.explain(e)}', gold: true),
          ]),
          data: (d) => ListView(children: [
            if (d == null)
              const Note(icon: Icons.info_outline, text: 'This job is not on your list.')
            else
              Group(children: [
                for (final s in d.currentSteps) Cell(icon: Icons.check_circle_outline, title: s.title, subtitle: s.status),
              ]),
          ]),
        ),
      ),
    );
  }
}
