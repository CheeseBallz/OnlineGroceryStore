import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../app_routes.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/layout_metrics.dart';
import '../../utils/validators.dart';
import '../../widgets/app_card.dart';
import '../../widgets/brand_wordmark.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/motion.dart';
import '../../widgets/skeletons.dart';

/// Customer profile tab: identity card, phone editing, password link and
/// logout.
class ProfileTab extends StatefulWidget {
  const ProfileTab({
    super.key,
    required this.profile,
    required this.loading,
    required this.error,
    required this.onReload,
    required this.onProfileUpdated,
    this.notifications,
  });

  final UserProfile? profile;
  final bool loading;
  final String? error;
  final Future<void> Function() onReload;
  final VoidCallback onProfileUpdated;
  final NotificationService? notifications;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motionController;
  bool _motionActive = false;

  UserProfile? get profile => widget.profile;
  bool get loading => widget.loading;
  String? get error => widget.error;
  Future<void> Function() get onReload => widget.onReload;
  VoidCallback get onProfileUpdated => widget.onProfileUpdated;
  NotificationService? get notifications => widget.notifications;

  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 860),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_motionActive) {
      _playMotion();
    } else if (prefersReducedMotion(context) && _motionController.value < 1) {
      _motionController.value = 1;
    }
    _motionActive = active;
  }

  void _playMotion() {
    if (prefersReducedMotion(context)) {
      _motionController.value = 1;
      return;
    }
    _motionController.forward(from: 0);
  }

  @override
  void dispose() {
    _motionController.dispose();
    super.dispose();
  }

  Future<void> _editPhone(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditFieldSheet(
        title: 'Edit phone number',
        description: 'Riders use this number to reach you about deliveries.',
        initialValue: profile?.phone ?? '',
        hintText: '03xxxxxxxxx',
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(11),
        ],
        validator: Validators.phone,
        saveLabel: 'Save phone',
        onSubmit: (value) async {
          final ok = await auth.updatePhone(value);
          return ok
              ? null
              : (auth.errorMessage ?? 'Could not save your phone number.');
        },
      ),
    );
    if (saved == true) {
      onProfileUpdated();
    }
  }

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
    final name = (profile?.name.trim().isNotEmpty ?? false)
        ? profile!.name.trim()
        : 'Customer';
    final email = (profile?.email.trim().isNotEmpty ?? false)
        ? profile!.email.trim()
        : (auth.user?.email ?? '');
    final username = profile?.username.trim() ?? '';
    final phone = profile?.phone.trim() ?? '';

    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          MotionReveal(
            key: const ValueKey('profile-motion-header'),
            animation: _motionController,
            end: 0.24,
            offset: const Offset(0, -10),
            child: const _ProfileHeader(),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                customerNavInset(context) + 24,
              ),
              children: [
                if (loading && profile == null)
                  MotionReveal(
                    key: const ValueKey('profile-motion-identity'),
                    animation: _motionController,
                    start: 0.04,
                    end: 0.34,
                    offset: const Offset(0, 18),
                    scaleFrom: 0.97,
                    child: const AppCard(
                      padding: EdgeInsets.all(18),
                      child: ProfileHeaderSkeleton(),
                    ),
                  )
                else ...[
                  MotionReveal(
                    key: const ValueKey('profile-motion-identity'),
                    animation: _motionController,
                    start: 0.04,
                    end: 0.34,
                    offset: const Offset(0, 18),
                    scaleFrom: 0.97,
                    child: AppCard(
                      padding: const EdgeInsets.all(18),
                      gradient: AppColors.softMintGradient,
                      borderColor: AppColors.leaf.withValues(alpha: 0.2),
                      child: MotionReveal(
                        key: const ValueKey('profile-motion-identity-content'),
                        animation: _motionController,
                        start: 0.34,
                        end: 0.72,
                        offset: const Offset(0, 8),
                        scaleFrom: 0.97,
                        curve: Curves.easeOutBack,
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                gradient: AppColors.ctaGradient,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x33206A2A),
                                    blurRadius: 14,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                name.isNotEmpty
                                    ? name.substring(0, 1).toUpperCase()
                                    : 'G',
                                style: GoogleFonts.poppins(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 18.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.charcoal,
                                    ),
                                  ),
                                  if (email.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                  if (username.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.8,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        '@$username',
                                        style: GoogleFonts.inter(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.forest,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    MotionReveal(
                      key: const ValueKey('profile-motion-error'),
                      animation: _motionController,
                      start: 0.28,
                      end: 0.60,
                      offset: const Offset(0, 10),
                      child: AppCard(
                        padding: const EdgeInsets.all(14),
                        color: AppColors.warningSoft,
                        borderColor: AppColors.warning.withValues(alpha: 0.25),
                        shadow: false,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.cloud_off_rounded,
                              size: 19,
                              color: AppColors.warningText,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                error!,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.warningText,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: loading ? null : onReload,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                MotionReveal(
                  key: const ValueKey('profile-motion-contact-header'),
                  animation: _motionController,
                  start: 0.12,
                  end: 0.30,
                  offset: const Offset(0, 12),
                  child: const SectionHeader(title: 'Contact details'),
                ),
                const SizedBox(height: 8),
                MotionReveal(
                  key: const ValueKey('profile-motion-contact-card'),
                  animation: _motionController,
                  start: 0.16,
                  end: 0.42,
                  offset: const Offset(0, 18),
                  scaleFrom: 0.97,
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        MotionReveal(
                          key: const ValueKey('profile-motion-contact-phone'),
                          animation: _motionController,
                          start: 0.42,
                          end: 0.74,
                          offset: const Offset(0, 8),
                          curve: Curves.easeOutBack,
                          child: _ContactRow(
                            icon: Icons.phone_iphone_rounded,
                            label: 'Phone number',
                            value: phone.isNotEmpty ? phone : 'Not added yet',
                            empty: phone.isEmpty,
                            editTooltip: 'Edit phone number',
                            onEdit: () => _editPhone(context),
                          ),
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        MotionReveal(
                          key: const ValueKey('profile-motion-contact-email'),
                          animation: _motionController,
                          start: 0.47,
                          end: 0.80,
                          offset: const Offset(0, 8),
                          curve: Curves.easeOutBack,
                          child: _ContactRow(
                            icon: Icons.mail_outline_rounded,
                            label: 'Email address',
                            value: email.isNotEmpty ? email : 'Not available',
                            empty: email.isEmpty,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (notifications != null) ...[
                  const SizedBox(height: 16),
                  MotionReveal(
                    key: const ValueKey('profile-motion-notifications-header'),
                    animation: _motionController,
                    start: 0.22,
                    end: 0.40,
                    offset: const Offset(0, 12),
                    child: const SectionHeader(title: 'Notifications'),
                  ),
                  const SizedBox(height: 8),
                  MotionReveal(
                    key: const ValueKey('profile-motion-notifications-card'),
                    animation: _motionController,
                    start: 0.26,
                    end: 0.52,
                    offset: const Offset(0, 18),
                    scaleFrom: 0.97,
                    child: _NotificationCard(
                      service: notifications!,
                      uid: auth.user?.uid,
                      motion: _motionController,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                MotionReveal(
                  key: const ValueKey('profile-motion-account-header'),
                  animation: _motionController,
                  start: 0.32,
                  end: 0.50,
                  offset: const Offset(0, 12),
                  child: const SectionHeader(title: 'Account'),
                ),
                const SizedBox(height: 8),
                MotionReveal(
                  key: const ValueKey('profile-motion-account-card'),
                  animation: _motionController,
                  start: 0.36,
                  end: 0.60,
                  offset: const Offset(0, 18),
                  scaleFrom: 0.97,
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        MotionReveal(
                          key: const ValueKey(
                            'profile-motion-account-password',
                          ),
                          animation: _motionController,
                          start: 0.60,
                          end: 0.90,
                          offset: const Offset(0, 8),
                          curve: Curves.easeOutBack,
                          child: _ActionRow(
                            icon: Icons.lock_reset_rounded,
                            label: 'Change password',
                            subtitle: 'Update the password for your account',
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.changePassword),
                          ),
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        MotionReveal(
                          key: const ValueKey('profile-motion-account-logout'),
                          animation: _motionController,
                          start: 0.65,
                          end: 0.96,
                          offset: const Offset(0, 8),
                          curve: Curves.easeOutBack,
                          child: _ActionRow(
                            icon: Icons.logout_rounded,
                            label: 'Log out',
                            subtitle: 'Sign out on this device',
                            danger: true,
                            busy: auth.isBusy,
                            onTap: auth.isBusy ? null : () => _logout(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                MotionReveal(
                  key: const ValueKey('profile-motion-footer'),
                  animation: _motionController,
                  start: 0.70,
                  end: 1.0,
                  offset: const Offset(0, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Center(
                        child: BrandWordmark(
                          fontSize: 17,
                          color: AppColors.forest,
                          dotColor: AppColors.leaf,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: Text(
                          'Fresh groceries, delivered to your door.',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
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

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.service,
    required this.uid,
    required this.motion,
  });

  final NotificationService service;
  final String? uid;
  final Animation<double> motion;

  Future<void> _requestPermission(BuildContext context) async {
    final currentUid = uid;
    if (currentUid == null) {
      return;
    }
    final state = await service.requestPermission(currentUid);
    if (!context.mounted) {
      return;
    }
    final registered = service.hasRegisteredToken;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          state == NotificationPermissionState.granted
              ? (registered
                    ? 'Notifications are on. We will alert you when a rider accepts your order.'
                    : 'Notifications are allowed, but this device could not be registered. Tap Retry.')
              : state == NotificationPermissionState.deniedPermanently
              ? 'Notifications are off. Enable them in your device settings.'
              : 'Notifications are still off.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final state = service.permission;
        final granted = state == NotificationPermissionState.granted;
        final blocked = state == NotificationPermissionState.deniedPermanently;
        final registered = service.hasRegisteredToken;
        final subtitle = switch (state) {
          NotificationPermissionState.granted =>
            registered
                ? "On — we'll alert you when a rider accepts your order."
                : 'Allowed, but this device is not registered yet. Tap Retry.',
          NotificationPermissionState.denied =>
            'Off — tap Turn on to allow order alert notifications.',
          NotificationPermissionState.deniedPermanently =>
            'Off — enable notifications in your device settings.',
          NotificationPermissionState.notDetermined =>
            'Turn on alerts so you know when a rider accepts your order.',
          NotificationPermissionState.unknown =>
            'Checking notification settings…',
        };
        return AppCard(
          padding: EdgeInsets.zero,
          child: MotionReveal(
            key: const ValueKey('profile-motion-notifications-content'),
            animation: motion,
            start: 0.52,
            end: 0.86,
            offset: const Offset(0, 8),
            curve: Curves.easeOutBack,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: AppColors.mint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      granted
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      size: 19,
                      color: AppColors.forest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order updates',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            height: 1.35,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (granted && registered)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'On',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                    )
                  else if (granted)
                    TextButton(
                      onPressed: uid == null
                          ? null
                          : () => _requestPermission(context),
                      child: const Text('Retry'),
                    )
                  else if (blocked)
                    TextButton(
                      onPressed: service.openSystemSettings,
                      child: const Text('Settings'),
                    )
                  else
                    TextButton(
                      onPressed: uid == null
                          ? null
                          : () => _requestPermission(context),
                      child: const Text('Turn on'),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader();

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
                        'Profile',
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
                        'Your account and contact details',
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
                    Icons.person_rounded,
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

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
    this.empty = false,
    this.onEdit,
    this.editTooltip,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool empty;
  final VoidCallback? onEdit;
  final String? editTooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: AppColors.forest),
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
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: empty ? FontWeight.w400 : FontWeight.w500,
                    color: empty ? AppColors.textHint : AppColors.charcoal,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: editTooltip ?? 'Edit',
              onPressed: onEdit,
              icon: const Icon(
                Icons.edit_outlined,
                size: 19,
                color: AppColors.leaf,
              ),
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback? onTap;
  final bool danger;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.forest;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: danger ? AppColors.errorSoft : AppColors.mint,
                shape: BoxShape.circle,
              ),
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: danger ? AppColors.error : AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: danger ? AppColors.error : AppColors.textHint,
            ),
          ],
        ),
      ),
    );
  }
}

class _EditFieldSheet extends StatefulWidget {
  const _EditFieldSheet({
    required this.title,
    required this.description,
    required this.initialValue,
    required this.hintText,
    required this.validator,
    required this.saveLabel,
    required this.onSubmit,
    this.keyboardType,
    this.inputFormatters,
  });

  final String title;
  final String description;
  final String initialValue;
  final String hintText;
  final FormFieldValidator<String> validator;
  final String saveLabel;
  final Future<String?> Function(String value) onSubmit;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<_EditFieldSheet> createState() => _EditFieldSheetState();
}

class _EditFieldSheetState extends State<_EditFieldSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;
  bool _saving = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _saving = true;
      _serverError = null;
    });
    final error = await widget.onSubmit(_controller.text.trim());
    if (!mounted) {
      return;
    }
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _serverError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: GoogleFonts.poppins(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.description,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _controller,
                autofocus: true,
                keyboardType: widget.keyboardType,
                inputFormatters: widget.inputFormatters,
                textInputAction: TextInputAction.done,
                validator: widget.validator,
                decoration: InputDecoration(hintText: widget.hintText),
              ),
              if (_serverError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _serverError!,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.error,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GradientButton(
                      label: widget.saveLabel,
                      height: 52,
                      isLoading: _saving,
                      onPressed: _saving ? null : _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
