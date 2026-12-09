import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/models/models.dart';

typedef MilestoneEdit = ({String title, int? percentage});

Future<MilestoneEdit?> showMilestoneDialog(
  BuildContext context, {
  required MiniGoal milestone,
  required List<MiniGoal> all,
}) => showDialog<MilestoneEdit>(
  context: context,
  builder: (_) => _MilestoneDialog(
    milestone: milestone,
    available:
        100 -
        all
            .where((m) => m.id != milestone.id)
            .fold(0, (sum, m) => sum + (m.percentage ?? 0)),
  ),
);

class _MilestoneDialog extends StatefulWidget {
  final MiniGoal milestone;

  /// The share of the goal other milestones have left over.
  final int available;

  const _MilestoneDialog({required this.milestone, required this.available});

  @override
  State<_MilestoneDialog> createState() => _MilestoneDialogState();
}

class _MilestoneDialogState extends State<_MilestoneDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.milestone.title);
  late final _share = TextEditingController(
    text: widget.milestone.percentage?.toString() ?? '',
  );

  @override
  void dispose() {
    _title.dispose();
    _share.dispose();
    super.dispose();
  }

  String? _checkShare(String? text) {
    if (text == null || text.isEmpty) return null;
    final value = int.tryParse(text) ?? 0;
    return value < 1 || value > widget.available
        ? 'Enter 1 to ${widget.available}'
        : null;
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (
      title: _title.text.trim(),
      percentage: int.tryParse(_share.text),
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit milestone'),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          TextFormField(
            controller: _title,
            autofocus: true,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Milestone',
              counterText: '',
            ),
            validator: (text) =>
                (text ?? '').trim().isEmpty ? 'Enter a name' : null,
          ),
          TextFormField(
            controller: _share,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Share of the goal',
              helperText: 'Leave empty to split evenly',
              suffixText: '%',
            ),
            validator: _checkShare,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
