import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/processing_service.dart';
import '../theme.dart';

class WrittenSummaryCard extends StatefulWidget {
  const WrittenSummaryCard({super.key, this.matchId, this.batchId})
    : assert((matchId == null) != (batchId == null));

  final String? matchId;
  final String? batchId;

  @override
  State<WrittenSummaryCard> createState() => _WrittenSummaryCardState();
}

class _WrittenSummaryCardState extends State<WrittenSummaryCard> {
  bool _loading = false;
  String? _summary;
  String? _error;

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final batchId = widget.batchId;
      final summary = batchId != null
          ? await ProcessingService.generateBatchRecap(batchId)
          : await ApiService.generateWrittenSummary(widget.matchId!);
      if (!mounted) return;
      setState(() => _summary = summary);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        color: AppColors.white,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.batchId == null ? 'Clip recap' : 'Match recap',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (summary != null)
                SelectableText(summary)
              else ...[
                if (_loading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  const Text('Writing the recap…'),
                ],
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                FilledButton(
                  onPressed: _loading ? null : _generate,
                  child: Text(
                    _error == null
                        ? 'Generate written summary'
                        : 'Retry written summary',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
