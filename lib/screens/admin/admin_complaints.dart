import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/complaint.dart';
import '../../services/complaint_service.dart';

class AdminComplaintsScreen extends StatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  State<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends State<AdminComplaintsScreen> {
  late final Stream<List<Complaint>> _complaintsStream;
  bool _unresolvedOnly = true;

  @override
  void initState() {
    super.initState();
    _complaintsStream = context.read<ComplaintService>().watchAllComplaints();
  }

  Future<void> _resolve(Complaint complaint) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<ComplaintService>().markResolved(complaint.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Complaint marked resolved.')),
      );
    } on ComplaintFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complaints')),
      body: SafeArea(
        child: Column(
          children: [
            SwitchListTile(
              title: const Text('Unresolved only'),
              value: _unresolvedOnly,
              onChanged: (value) {
                setState(() {
                  _unresolvedOnly = value;
                });
              },
            ),
            const Divider(height: 1),
            Expanded(
              child: StreamBuilder<List<Complaint>>(
                stream: _complaintsStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Could not load complaints. Check your connection.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  final all = snapshot.data ?? const <Complaint>[];
                  final complaints = _unresolvedOnly
                      ? all.where((complaint) => !complaint.resolved).toList()
                      : all;
                  if (complaints.isEmpty) {
                    return Center(
                      child: Text(
                        _unresolvedOnly
                            ? 'No unresolved complaints.'
                            : 'No complaints yet.',
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: complaints.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final complaint = complaints[index];
                      return Card(
                        child: ListTile(
                          leading: Icon(
                            complaint.resolved
                                ? Icons.check_circle_outline
                                : Icons.report_outlined,
                          ),
                          title: Text(complaint.text),
                          subtitle: Text(
                            'Customer: ${complaint.uid}'
                            '${complaint.createdAt == null ? '' : '\n${complaint.createdAt!.toLocal()}'}',
                          ),
                          isThreeLine: complaint.createdAt != null,
                          trailing: complaint.resolved
                              ? const Chip(label: Text('Resolved'))
                              : TextButton(
                                  onPressed: () => _resolve(complaint),
                                  child: const Text('Resolve'),
                                ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
