import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/role_models.dart';
import '../providers/auth_provider.dart';
import '../services/role_service.dart';
import '../theme/app_colors.dart';
import '../utils/validators.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/gradient_button.dart';

enum RiderGateStatus { pending, rejected, disabled }

/// Status screen for pending, rejected and disabled rider accounts.
class RiderStatusScreen extends StatelessWidget {
  const RiderStatusScreen({super.key, required this.status});

  final RiderGateStatus status;

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final success = await auth.logout();
    if (!context.mounted || success) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(auth.errorMessage ?? 'Could not sign out.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final isPending = status == RiderGateStatus.pending;
    final isRejected = status == RiderGateStatus.rejected;
    final title = status == RiderGateStatus.disabled
        ? 'Account disabled'
        : 'Rider account';
    final headline = isPending
        ? 'Application pending'
        : isRejected
        ? 'Application rejected'
        : 'Account disabled';
    final message = isPending
        ? 'An admin needs to approve your rider application before you can '
              'accept deliveries. This screen updates automatically after '
              'approval.'
        : isRejected
        ? 'Your rider application was not approved. You can edit your '
              'details and reapply.'
        : 'An admin has disabled this account. Contact support if you '
              'believe this is a mistake.';
    final icon = isPending
        ? Icons.hourglass_top_rounded
        : isRejected
        ? Icons.cancel_outlined
        : Icons.block_rounded;
    final iconColor = isRejected ? AppColors.error : AppColors.warningText;
    final iconBackground = isRejected
        ? AppColors.errorSoft
        : AppColors.warningSoft;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(
        title: title,
        actions: [
          IconButton(
            tooltip: 'Refresh status',
            onPressed: auth.isBusy ? null : auth.refreshAccess,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
                    child: Column(
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: status == RiderGateStatus.disabled
                                ? AppColors.fieldFill
                                : iconBackground,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            size: 40,
                            color: status == RiderGateStatus.disabled
                                ? AppColors.textSecondary
                                : iconColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          headline,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13.5,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if ((auth.user?.email ?? '').isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.mintLight,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.email_outlined,
                                  size: 15,
                                  color: AppColors.forest,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    auth.user?.email ?? '',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.forestDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (isRejected)
                    GradientButton(
                      label: 'Edit and reapply',
                      icon: Icons.edit_outlined,
                      onPressed: auth.isBusy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const RiderReapplyScreen(),
                              ),
                            ),
                    ),
                  if (isPending)
                    GradientButton(
                      label: 'Check status',
                      icon: Icons.refresh_rounded,
                      isLoading: auth.isBusy,
                      onPressed: auth.isBusy ? null : auth.refreshAccess,
                    ),
                  if (!isPending) const SizedBox(height: 4),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: auth.isBusy ? null : () => _logout(context),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Logout'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rejected riders can edit the application and resubmit it.
class RiderReapplyScreen extends StatefulWidget {
  const RiderReapplyScreen({super.key});

  @override
  State<RiderReapplyScreen> createState() => _RiderReapplyScreenState();
}

class _RiderReapplyScreenState extends State<RiderReapplyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cnicController = TextEditingController();
  final _licenseController = TextEditingController();
  final _vehicleController = TextEditingController();
  RiderApplication? _application;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _error = 'You are not signed in.';
      });
      return;
    }
    try {
      final application = await context.read<RoleService>().fetchApplication(
        uid,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _application = application;
        _nameController.text = application?.name ?? '';
        _phoneController.text = application?.phone ?? '';
        _cnicController.text = application?.cnic ?? '';
        _licenseController.text = application?.licenseNumber ?? '';
        _vehicleController.text = application?.vehicleNumber ?? '';
        _loading = false;
        _error = application == null
            ? 'No rider application was found for this account.'
            : null;
      });
    } on RoleFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = failure.message;
      });
    }
  }

  Future<void> _submit() async {
    if (_application == null || _formKey.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _saving = true;
    });
    try {
      final updated = RiderApplication(
        uid: _application!.uid,
        name: _nameController.text.trim(),
        email: _application!.email,
        phone: _phoneController.text.trim(),
        cnic: _cnicController.text.trim(),
        licenseNumber: _licenseController.text.trim(),
        vehicleNumber: _vehicleController.text.trim(),
      );
      await context.read<RoleService>().reapplyRider(updated);
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      context.read<AuthProvider>().refreshAccess();
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Application re-submitted for review.')),
      );
    } on RoleFailure catch (failure) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _cnicController.dispose();
    _licenseController.dispose();
    _vehicleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'Reapply as rider'),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: AppCard(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: AppColors.errorSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.error,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              fontSize: 13.5,
                              color: AppColors.charcoal,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          GradientButton(
                            label: 'Retry',
                            icon: Icons.refresh_rounded,
                            onPressed: _load,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Update your application',
                            style: textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Fix the details below and re-submit for admin '
                            'review.',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          AppCard(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Full name',
                                    prefixIcon: Icon(
                                      Icons.person_outline_rounded,
                                    ),
                                  ),
                                  validator: Validators.name,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  initialValue: _application?.email ?? '',
                                  readOnly: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Email (cannot be changed)',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(11),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Phone number',
                                    hintText: '03xxxxxxxxx',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                  validator: Validators.phone,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _cnicController,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'CNIC',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                  validator: Validators.cnic,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _licenseController,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Driving license number',
                                    prefixIcon: Icon(
                                      Icons.credit_card_outlined,
                                    ),
                                  ),
                                  validator: Validators.licenseNumber,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _vehicleController,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Vehicle number',
                                    prefixIcon: Icon(
                                      Icons.two_wheeler_outlined,
                                    ),
                                  ),
                                  validator: Validators.vehicleNumber,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          GradientButton(
                            label: 'Re-submit application',
                            icon: Icons.send_rounded,
                            isLoading: _saving,
                            onPressed: _saving ? null : _submit,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
