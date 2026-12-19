import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../app_routes.dart';
import '../../models/complaint.dart';
import '../../providers/auth_provider.dart';
import '../../services/complaint_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/layout_metrics.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';

class _FaqEntry {
  const _FaqEntry(this.question, this.answer);

  final String question;
  final String answer;
}

const List<_FaqEntry> _customerFaqs = [
  _FaqEntry(
    'How do I place an order?',
    'Add items to your cart, open Checkout, choose your delivery pin on the '
        'map, review your bill with Cash on Delivery, and place the order.',
  ),
  _FaqEntry(
    'What payment methods are supported?',
    'Cash on Delivery (COD) is supported. Card payments are not available yet.',
  ),
  _FaqEntry(
    'How is delivery charged?',
    'The final delivery fee is shown on your bill before you place the order. '
        'It is calculated from the road distance between the store and your '
        'delivery pin, plus the total order weight and the number of distinct '
        'items in your cart. Deliveries are limited to 20 km by road.',
  ),
  _FaqEntry(
    'How do I set or reuse my delivery address?',
    'Choose your delivery pin on the map at Checkout and edit the address if '
        'needed. Your address is saved when you continue to the bill. Later, '
        'Checkout shows it under Previously saved address with a Use button to '
        'reuse it. If it cannot be located, pick the pin on the map instead.',
  ),
  _FaqEntry(
    'How do I track my order?',
    'The Home screen shows your active order, and the Orders tab shows live '
        'status and order history. Orders move from Pending to Assigned once '
        'a rider accepts, then to Delivered.',
  ),
];

/// Support tab with complaint entry, history and FAQ.
class SupportTab extends StatefulWidget {
  const SupportTab({super.key});

  @override
  State<SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<SupportTab> {
  String? _complaintsUid;
  Stream<List<Complaint>>? _complaintsStream;

  // Creates the complaint stream only once per signed-in user.
  Stream<List<Complaint>>? _streamForUid(String? uid) {
    if (uid == null) {
      return null;
    }
    if (_complaintsUid != uid || _complaintsStream == null) {
      _complaintsUid = uid;
      _complaintsStream = context
          .read<ComplaintService>()
          .watchCustomerComplaints(uid);
    }
    return _complaintsStream;
  }

  void _openComplaintScreen() {
    Navigator.of(context).pushNamed(AppRoutes.submitComplaint);
  }

  void _showFaq() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Frequently asked questions'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _customerFaqs.length; i++) ...[
                  Text(
                    _customerFaqs[i].question,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(_customerFaqs[i].answer),
                  if (i < _customerFaqs.length - 1) const SizedBox(height: 12),
                ],
                const Divider(height: 24),
                const Text(
                  'Need help with an order? Submit a complaint and an admin '
                  'will review it.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              key: const ValueKey('faq-submit-complaint'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _openComplaintScreen();
              },
              child: const Text('Submit a complaint'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user?.uid;
    final complaintsStream = _streamForUid(uid);
    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          const _SupportHeader(),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                customerNavInset(context) + 24,
              ),
              children: [
                AppCard(
                  key: const ValueKey('support-complaint-entry'),
                  padding: EdgeInsets.zero,
                  onTap: _openComplaintScreen,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.mint,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: AppColors.forest,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Submit a complaint',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tell us about an order issue or query',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Your complaints',
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                if (complaintsStream == null)
                  Text(
                    'Sign in to see your complaint history.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  StreamBuilder<List<Complaint>>(
                    stream: complaintsStream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return Text(
                          'Could not load your complaint history.',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        );
                      }
                      final complaints = snapshot.data ?? const <Complaint>[];
                      if (complaints.isEmpty) {
                        return Text(
                          'No complaints submitted yet.',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < complaints.length; i++)
                            _ComplaintHistoryCard(
                              complaint: complaints[i],
                              fallbackNumber: complaints.length - i,
                            ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 14),
                AppCard(
                  key: const ValueKey('support-faq-card'),
                  padding: EdgeInsets.zero,
                  onTap: _showFaq,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.mint,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            Icons.help_outline_rounded,
                            color: AppColors.forest,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'View FAQ',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Answers to five common questions',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComplaintHistoryCard extends StatelessWidget {
  const _ComplaintHistoryCard({
    required this.complaint,
    required this.fallbackNumber,
  });

  final Complaint complaint;
  final int fallbackNumber;

  @override
  Widget build(BuildContext context) {
    final resolved = complaint.resolved;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  complaint.displayCode(fallbackNumber),
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.forestDark,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: resolved
                      ? AppColors.successSoft
                      : AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  resolved ? 'Resolved' : 'Open',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: resolved ? AppColors.success : AppColors.warningText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            complaint.text,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.charcoal,
            ),
          ),
          if (complaint.createdAt != null) ...[
            const SizedBox(height: 6),
            Text(
              formatDateTime(complaint.createdAt!),
              style: GoogleFonts.inter(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SupportHeader extends StatelessWidget {
  const _SupportHeader();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
              color: Color(0x29206A2A),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Support',
                        style: GoogleFonts.poppins(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.15,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'We are here to help with your orders',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.support_agent_rounded,
                    color: AppColors.limeBright,
                    size: 23,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
