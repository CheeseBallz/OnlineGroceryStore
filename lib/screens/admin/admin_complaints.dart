import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import 'admin_complaint_detail.dart';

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

  void _openComplaint(Complaint complaint, int number) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            AdminComplaintDetailScreen(complaint: complaint, number: number),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'Complaints'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: SwitchListTile(
                  title: Text(
                    'Unresolved only',
                    style: textTheme.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.charcoal,
                    ),
                  ),
                  secondary: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.mint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.filter_alt_outlined,
                      size: 18,
                      color: AppColors.forest,
                    ),
                  ),
                  value: _unresolvedOnly,
                  activeThumbColor: AppColors.leaf,
                  activeTrackColor: AppColors.mint,
                  onChanged: (value) {
                    setState(() {
                      _unresolvedOnly = value;
                    });
                  },
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Complaint>>(
                stream: _complaintsStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const ListSkeleton(itemCount: 4, itemHeight: 126);
                  }
                  if (snapshot.hasError) {
                    return const AppErrorState(
                      message:
                          'Could not load complaints. Check your connection.',
                    );
                  }
                  final all = snapshot.data ?? const <Complaint>[];
                  final complaints = _unresolvedOnly
                      ? all.where((complaint) => !complaint.resolved).toList()
                      : all;
                  if (complaints.isEmpty) {
                    return AppEmptyState(
                      icon: Icons.support_agent_rounded,
                      title: _unresolvedOnly
                          ? 'No unresolved complaints.'
                          : 'No complaints yet.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    itemCount: complaints.length,
                    itemBuilder: (context, index) {
                      final complaint = complaints[index];
                      final number = index + 1;
                      return AppCard(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        onTap: () => _openComplaint(complaint, number),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: complaint.resolved
                                    ? AppColors.successSoft
                                    : AppColors.warningSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                complaint.resolved
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.report_outlined,
                                size: 19,
                                color: complaint.resolved
                                    ? AppColors.success
                                    : AppColors.warningText,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.mint,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          '#$number',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.forest,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: complaint.resolved
                                              ? AppColors.successSoft
                                              : AppColors.warningSoft,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          complaint.resolved
                                              ? 'Resolved'
                                              : 'Unresolved',
                                          style: GoogleFonts.inter(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: complaint.resolved
                                                ? AppColors.success
                                                : AppColors.warningText,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: AppColors.textHint,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    complaint.text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.charcoal,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Customer: ${complaint.uid}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  if (complaint.createdAt != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        formatDateTime(complaint.createdAt!),
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: 11.5,
                                          color: AppColors.textHint,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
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
