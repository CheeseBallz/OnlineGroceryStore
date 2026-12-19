import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/complaint_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/validators.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';

/// Dedicated screen for submitting a customer complaint or query.
class SubmitComplaintScreen extends StatefulWidget {
  const SubmitComplaintScreen({super.key});

  @override
  State<SubmitComplaintScreen> createState() => _SubmitComplaintScreenState();
}

class _SubmitComplaintScreenState extends State<SubmitComplaintScreen> {
  final _complaintFormKey = GlobalKey<FormState>();
  final _complaintController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _complaintController.dispose();
    super.dispose();
  }

  /// Validates and saves the complaint, then shows its generated ticket code.
  Future<void> _submitComplaint() async {
    if (_complaintFormKey.currentState?.validate() != true) {
      return;
    }

    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be signed in to submit a complaint.'),
        ),
      );
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isSubmitting = true;
    });

    try {
      final ticketCode = await context
          .read<ComplaintService>()
          .submitComplaintWithCode(
            uid: uid,
            text: _complaintController.text.trim(),
          );

      if (!mounted) {
        return;
      }
      _complaintController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ticketCode == null || ticketCode.isEmpty
                ? 'Complaint submitted. Thank you for your feedback.'
                : 'Complaint submitted. Ticket code: $ticketCode. '
                      'Keep this code for follow-up.',
          ),
        ),
      );
    } on ComplaintFailure catch (failure) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not submit your complaint. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(
        title: 'Submit a complaint',
        subtitle: 'An admin will review your complaint',
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: AppCard(
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: _complaintFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: AppColors.forest,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Describe your issue',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Include order details or anything else '
                                  'that helps us resolve it.',
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const ValueKey('complaint-field'),
                        controller: _complaintController,
                        maxLines: 5,
                        maxLength: Validators.maxComplaintLength,
                        decoration: const InputDecoration(
                          hintText:
                              'Describe your issue '
                              '(max ${Validators.maxComplaintLength} characters)',
                        ),
                        validator: Validators.complaint,
                      ),
                      const SizedBox(height: 6),
                      GradientButton(
                        key: const ValueKey('complaint-submit'),
                        label: 'Submit complaint',
                        icon: Icons.send_rounded,
                        height: 52,
                        isLoading: _isSubmitting,
                        onPressed: _isSubmitting ? null : _submitComplaint,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
