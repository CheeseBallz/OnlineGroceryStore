import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/pill_segmented_control.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import 'admin_complaint_detail.dart';

enum _ComplaintFilter { all, unresolved, resolved }

/// Admin list of customer support complaints with status filters.
class AdminComplaintsScreen extends StatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  State<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends State<AdminComplaintsScreen> {
  late final Stream<List<Complaint>> _complaintsStream;
  _ComplaintFilter _filter = _ComplaintFilter.unresolved;
  // Caches profile lookups so each customer UID is fetched at most once.
  final Map<String, Future<String?>> _emailFutures = <String, Future<String?>>{};
  final Map<String, String> _resolvedEmails = <String, String>{};

  @override
  void initState() {
    super.initState();
    _complaintsStream = context.read<ComplaintService>().watchAllComplaints();
  }

  Future<String?> _emailFutureFor(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return Future<String?>.value(null);
    }
    return _emailFutures.putIfAbsent(cleanUid, () async {
      try {
        final profile = await context.read<AuthService>().fetchProfile(
          cleanUid,
        );
        final email = profile?.email.trim() ?? '';
        if (email.isNotEmpty) {
          _resolvedEmails[cleanUid] = email;
          return email;
        }
      } catch (_) {
        // Fall back to UID when the profile lookup fails.
      }
      return null;
    });
  }

  void _openComplaint(Complaint complaint, int number) {
    final cachedEmail = _resolvedEmails[complaint.uid.trim()];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminComplaintDetailScreen(
          complaint: complaint,
          number: number,
          customerEmail: cachedEmail,
        ),
      ),
    );
  }

  /// Legacy complaints without a stored ticket code still need a number that
  /// does not change when the admin switches between complaint filters.
  Map<String, int> _legacyNumbers(List<Complaint> all) {
    final legacy =
        all.where((complaint) => complaint.ticketCode.trim().isEmpty).toList()
          ..sort((a, b) {
            final aDate = a.createdAt;
            final bDate = b.createdAt;
            if (aDate == null && bDate == null) {
              return a.id.compareTo(b.id);
            }
            if (aDate == null) {
              return 1;
            }
            if (bDate == null) {
              return -1;
            }
            final byDate = aDate.compareTo(bDate);
            return byDate != 0 ? byDate : a.id.compareTo(b.id);
          });
    return {
      for (var index = 0; index < legacy.length; index++)
        legacy[index].id: index + 1,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'Complaints'),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<Complaint>>(
          stream: _complaintsStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const ListSkeleton(itemCount: 4, itemHeight: 126);
            }
            if (snapshot.hasError) {
              return const AppErrorState(
                message: 'Could not load complaints. Check your connection.',
              );
            }
            final all = snapshot.data ?? const <Complaint>[];
            final unresolved = all
                .where((complaint) => !complaint.resolved)
                .toList(growable: false);
            final resolved = all
                .where((complaint) => complaint.resolved)
                .toList(growable: false);
            final complaints = switch (_filter) {
              _ComplaintFilter.all => all,
              _ComplaintFilter.unresolved => unresolved,
              _ComplaintFilter.resolved => resolved,
            };
            final legacyNumbers = _legacyNumbers(all);

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: PillSegmentedControl<_ComplaintFilter>(
                    segments: [
                      PillSegment(
                        value: _ComplaintFilter.all,
                        label: 'All (${all.length})',
                      ),
                      PillSegment(
                        value: _ComplaintFilter.unresolved,
                        label: 'Unresolved (${unresolved.length})',
                      ),
                      PillSegment(
                        value: _ComplaintFilter.resolved,
                        label: 'Resolved (${resolved.length})',
                      ),
                    ],
                    selected: _filter,
                    onChanged: (value) {
                      setState(() {
                        _filter = value;
                      });
                    },
                    height: 46,
                    padding: const EdgeInsets.all(4),
                  ),
                ),
                Expanded(
                  child: complaints.isEmpty
                      ? AppEmptyState(
                          icon: Icons.support_agent_rounded,
                          title: switch (_filter) {
                            _ComplaintFilter.unresolved =>
                              'No unresolved complaints.',
                            _ComplaintFilter.resolved =>
                              'No resolved complaints yet.',
                            _ComplaintFilter.all => 'No complaints yet.',
                          },
                          message: switch (_filter) {
                            _ComplaintFilter.unresolved =>
                              'New customer complaints will appear here.',
                            _ComplaintFilter.resolved =>
                              'Resolved tickets will be kept here.',
                            _ComplaintFilter.all =>
                              'Customer complaints will appear here.',
                          },
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          itemCount: complaints.length,
                          itemBuilder: (context, index) {
                            final complaint = complaints[index];
                            final number = legacyNumbers[complaint.id] ?? 0;
                            final code = complaint.displayCode(number);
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.mint,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                code,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.forest,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: complaint.resolved
                                                    ? AppColors.successSoft
                                                    : AppColors.warningSoft,
                                                borderRadius:
                                                    BorderRadius.circular(12),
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
                                        FutureBuilder<String?>(
                                          future: _emailFutureFor(
                                            complaint.uid,
                                          ),
                                          initialData:
                                              _resolvedEmails[complaint.uid
                                                  .trim()],
                                          builder: (context, emailSnapshot) {
                                            final email =
                                                emailSnapshot.data?.trim() ??
                                                '';
                                            final label = email.isNotEmpty
                                                ? email
                                                : complaint.uid;
                                            return Text(
                                              'Customer: $label',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    fontSize: 11.5,
                                                    color: AppColors
                                                        .textSecondary,
                                                  ),
                                            );
                                          },
                                        ),
                                        if (complaint.createdAt != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            child: Text(
                                              formatDateTime(
                                                complaint.createdAt!,
                                              ),
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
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
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
