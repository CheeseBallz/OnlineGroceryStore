import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';

/// Full-screen admin view for one complaint, opened from the numbered list.
class AdminComplaintDetailScreen extends StatefulWidget {
  const AdminComplaintDetailScreen({
    super.key,
    required this.complaint,
    required this.number,
    this.customerEmail,
  });

  final Complaint complaint;
  final int number;
  final String? customerEmail;

  @override
  State<AdminComplaintDetailScreen> createState() =>
      _AdminComplaintDetailScreenState();
}

class _AdminComplaintDetailScreenState
    extends State<AdminComplaintDetailScreen> {
  bool _resolving = false;
  late Complaint _complaint;
  late bool _resolved;
  DateTime? _resolvedAt;
  String? _customerEmail;
  StreamSubscription<Complaint?>? _complaintSubscription;

  @override
  void initState() {
    super.initState();
    _complaint = widget.complaint;
    _resolved = widget.complaint.resolved;
    _resolvedAt = widget.complaint.resolvedAt;
    final initialEmail = widget.customerEmail?.trim() ?? '';
    _customerEmail = initialEmail.isEmpty ? null : initialEmail;
    if (_customerEmail == null) {
      unawaited(_loadCustomerEmail(widget.complaint.uid));
    }
    _complaintSubscription = context
        .read<ComplaintService>()
        .watchComplaint(widget.complaint.id)
        .listen(
          (live) {
            if (live == null || !mounted) {
              return;
            }
            setState(() {
              _complaint = live;
              _resolved = live.resolved;
              _resolvedAt = live.resolvedAt;
            });
          },
          onError: (_) {
            // Keep showing the snapshot passed from the list; the resolve
            // action still surfaces any write failure to the admin.
          },
        );
  }

  @override
  void dispose() {
    _complaintSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadCustomerEmail(String uid) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return;
    }
    try {
      final profile = await context.read<AuthService>().fetchProfile(cleanUid);
      final email = profile?.email.trim() ?? '';
      if (email.isNotEmpty && mounted) {
        setState(() {
          _customerEmail = email;
        });
      }
    } catch (_) {
      // Keep the UID fallback if the profile lookup fails.
    }
  }

  /// Marks the complaint resolved and updates the screen immediately.
  Future<void> _markResolved() async {
    if (_resolving || _resolved) {
      return;
    }
    setState(() {
      _resolving = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<ComplaintService>().markResolved(widget.complaint.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _resolved = true;
        _resolvedAt = DateTime.now();
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Complaint marked resolved.')),
      );
    } on ComplaintFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not resolve this complaint.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _resolving = false;
        });
      }
    }
  }

  Future<void> _copy(String value, String successMessage) async {
    final text = value.trim();
    if (text.isEmpty) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(successMessage)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(const SnackBar(content: Text('Could not copy.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final complaint = _complaint;
    final code = complaint.displayCode(widget.number);
    final email = _customerEmail?.trim() ?? '';
    final customerIdentifier = email.isNotEmpty ? email : complaint.uid.trim();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(
        title: 'Complaint details',
        subtitle: code,
        actions: [
          IconButton(
            tooltip: 'Copy ticket code',
            onPressed: code.trim().isEmpty
                ? null
                : () => _copy(code, 'Ticket code copied.'),
            icon: const Icon(
              Icons.confirmation_number_outlined,
              color: Colors.white,
            ),
          ),
          IconButton(
            tooltip: 'Copy customer email',
            onPressed: customerIdentifier.isEmpty
                ? null
                : () => _copy(customerIdentifier, 'Customer email copied.'),
            icon: const Icon(Icons.email_outlined, color: Colors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            AppCard(
              padding: const EdgeInsets.all(18),
              gradient: _resolved
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.successSoft, Color(0xFFF1FAF3)],
                    )
                  : AppColors.softMintGradient,
              borderColor: _resolved
                  ? AppColors.success.withValues(alpha: 0.3)
                  : AppColors.leaf.withValues(alpha: 0.2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.ctaGradient,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _StatusChip(resolved: _resolved),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Complaint $code',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Complaint message',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    complaint.text.isEmpty ? '—' : complaint.text,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.charcoal,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _DetailRow(
                    icon: Icons.email_outlined,
                    label: 'Customer email',
                    value: customerIdentifier.isEmpty
                        ? '—'
                        : customerIdentifier,
                  ),
                  const Divider(height: 22, color: AppColors.border),
                  _DetailRow(
                    icon: Icons.schedule_rounded,
                    label: 'Submitted',
                    value: complaint.createdAt == null
                        ? '—'
                        : formatDateTime(complaint.createdAt!),
                  ),
                  const Divider(height: 22, color: AppColors.border),
                  _DetailRow(
                    icon: Icons.task_alt_rounded,
                    label: 'Resolved',
                    value: _resolved
                        ? (_resolvedAt == null
                              ? 'Resolved just now'
                              : formatDateTime(_resolvedAt!))
                        : 'Not resolved yet',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_resolved)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.successSoft,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This complaint has been marked resolved.',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              GradientButton(
                label: 'Mark resolved',
                icon: Icons.task_alt_rounded,
                isLoading: _resolving,
                onPressed: _resolving ? null : _markResolved,
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.resolved});

  final bool resolved;

  @override
  Widget build(BuildContext context) {
    final color = resolved ? AppColors.success : AppColors.warningText;
    final background = resolved ? AppColors.successSoft : AppColors.warningSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        resolved ? 'Resolved' : 'Unresolved',
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: AppColors.mint,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: AppColors.forest),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
