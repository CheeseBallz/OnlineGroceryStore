import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/role_models.dart';
import '../providers/auth_provider.dart';
import '../services/role_service.dart';
import '../utils/validators.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: Text(
          status == RiderGateStatus.disabled ? 'Account disabled' : 'Rider account',
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh status',
            onPressed: auth.isBusy ? null : auth.refreshAccess,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    status == RiderGateStatus.pending
                        ? Icons.hourglass_top
                        : status == RiderGateStatus.rejected
                        ? Icons.cancel_outlined
                        : Icons.block,
                    size: 72,
                    color: status == RiderGateStatus.rejected
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isPending
                        ? 'Application pending'
                        : isRejected
                        ? 'Application rejected'
                        : 'Account disabled',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isPending
                        ? 'An admin needs to approve your rider application '
                              'before you can accept deliveries. This screen '
                              'updates automatically after approval.'
                        : isRejected
                        ? 'Your rider application was not approved. You can '
                              'edit your details and reapply.'
                        : 'An admin has disabled this account. Contact support '
                              'if you believe this is a mistake.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    auth.user?.email ?? '',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  if (isRejected)
                    FilledButton.icon(
                      onPressed: auth.isBusy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const RiderReapplyScreen(),
                              ),
                            ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit and reapply'),
                    ),
                  if (isPending)
                    FilledButton.icon(
                      onPressed: auth.isBusy ? null : auth.refreshAccess,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Check status'),
                    ),
                  if (!isPending) const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: auth.isBusy ? null : () => _logout(context),
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout'),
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
      final application = await context
          .read<RoleService>()
          .fetchApplication(uid);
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
    return Scaffold(
      appBar: AppBar(title: const Text('Reapply as rider')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                        ),
                        validator: Validators.name,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: _application?.email ?? '',
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Email (cannot be changed)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone number',
                        ),
                        validator: Validators.phone,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _cnicController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'CNIC'),
                        validator: Validators.cnic,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _licenseController,
                        decoration: const InputDecoration(
                          labelText: 'Driving license number',
                        ),
                        validator: Validators.licenseNumber,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _vehicleController,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle number',
                        ),
                        validator: Validators.vehicleNumber,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _saving ? null : _submit,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Re-submit application'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
