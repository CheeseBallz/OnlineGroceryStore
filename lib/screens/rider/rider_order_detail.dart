import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../services/order_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/validators.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/order_details.dart';
import '../../widgets/state_views.dart';

/// Order details screen for riders to accept, deliver, or return an order.
class RiderOrderDetailScreen extends StatefulWidget {
  const RiderOrderDetailScreen({
    super.key,
    required this.order,
    required this.canClaim,
  });

  final Order order;
  final bool canClaim;

  @override
  State<RiderOrderDetailScreen> createState() => _RiderOrderDetailScreenState();
}

class _RiderOrderDetailScreenState extends State<RiderOrderDetailScreen> {
  bool _busy = false;
  late final Stream<Order?> _orderStream = widget.canClaim
      ? const Stream<Order?>.empty()
      : context.read<OrderService>().watchOrder(widget.order.id);

  /// Claims the pending order using the rider's real profile name.
  Future<void> _claim() async {
    if (_busy) {
      return;
    }
    final auth = context.read<AuthProvider>();
    final uid = auth.user?.uid;
    var riderName = '';
    try {
      final profile = await auth.fetchProfile();
      riderName = profile?.name.trim() ?? '';
    } catch (_) {
      // Never use an invented name: Firestore rules verify riderName against
      // the rider's users/{uid} profile document.
    }
    if (!mounted) {
      return;
    }
    if (uid == null || riderName.isEmpty) {
      _showMessage('Could not read your rider profile.');
      return;
    }
    await _run(
      () => context.read<OrderService>().claimOrder(
        orderId: widget.order.id,
        riderId: uid,
        riderName: riderName,
      ),
      successMessage: 'Order accepted. Deliver it to the customer.',
    );
  }

  /// Marks the assigned order as delivered with a server timestamp.
  Future<void> _deliver() async {
    if (_busy) {
      return;
    }
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) {
      return;
    }
    await _run(
      () => context.read<OrderService>().markDelivered(
        orderId: widget.order.id,
        riderId: uid,
      ),
      successMessage: 'Order marked delivered.',
    );
  }

  /// Asks for a reason and returns the order to the pool for another rider.
  Future<void> _unableToDeliver() async {
    if (_busy) {
      return;
    }
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) {
      return;
    }
    String name = (widget.order.riderName ?? '').trim();
    if (name.isEmpty) {
      try {
        final profile = await context.read<AuthProvider>().fetchProfile();
        name = profile?.name.trim() ?? '';
      } catch (_) {
        name = '';
      }
    }
    if (!mounted) {
      return;
    }
    if (name.isEmpty) {
      _showMessage('Could not read your rider profile.');
      return;
    }
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReturnReasonDialog(),
    );
    if (reason == null || !mounted) {
      return;
    }
    await _run(
      () => context.read<OrderService>().returnOrder(
        orderId: widget.order.id,
        riderId: uid,
        riderName: name,
        reason: reason,
      ),
      successMessage:
          'Order returned to the available list for another attempt.',
    );
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(successMessage)));
    } on OrderFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update this order. Retry.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.canClaim) {
      return _buildDetail(context, widget.order);
    }
    return StreamBuilder<Order?>(
      stream: _orderStream,
      initialData: widget.order,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            appBar: GradientAppBar(title: 'Order details'),
            body: SafeArea(
              top: false,
              child: AppErrorState(message: 'Could not load order details.'),
            ),
          );
        }
        final order = snapshot.data;
        if (order == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            appBar: GradientAppBar(title: 'Order details'),
            body: SafeArea(
              top: false,
              child: AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Order unavailable',
                message: 'This order is no longer available to your account.',
              ),
            ),
          );
        }
        return _buildDetail(context, order);
      },
    );
  }

  Widget _buildDetail(BuildContext context, Order order) {
    final textTheme = Theme.of(context).textTheme;
    final uid = context.watch<AuthProvider>().user?.uid;
    final isAssigned =
        order.status == OrderStatuses.assigned &&
        order.riderId != null &&
        order.riderId == uid;
    final terminal =
        order.status == OrderStatuses.delivered ||
        order.status == OrderStatuses.cancelled;

    Widget? actions;
    if (widget.canClaim && order.canBeClaimed && order.isSummary) {
      actions = GradientButton(
        label: 'Accept order',
        icon: Icons.check_circle_outline_rounded,
        isLoading: _busy,
        onPressed: _busy ? null : _claim,
      );
    } else if (isAssigned) {
      actions = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GradientButton(
            label: 'Mark delivered',
            icon: Icons.done_all_rounded,
            isLoading: _busy,
            onPressed: _busy ? null : _deliver,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _unableToDeliver,
              icon: const Icon(Icons.report_outlined),
              label: const Text('Unable to deliver'),
            ),
          ),
        ],
      );
    } else if (terminal) {
      actions = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.mintLight,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          'This delivery is closed.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'Order details'),
      body: SafeArea(
        top: false,
        child: OrderDetailsView(
          order: order,
          showInternal: !order.isSummary,
          actions: actions,
        ),
      ),
    );
  }
}

class _ReturnReasonDialog extends StatefulWidget {
  const _ReturnReasonDialog();

  @override
  State<_ReturnReasonDialog> createState() => _ReturnReasonDialogState();
}

class _ReturnReasonDialogState extends State<_ReturnReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _controller.text.trim();
    if (reason.length < 3) {
      setState(() {
        _error = 'Please enter a short reason.';
      });
      return;
    }
    if (reason.length > Validators.maxReasonLength) {
      setState(() {
        _error = 'Reason cannot exceed ${Validators.maxReasonLength} characters.';
      });
      return;
    }
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Unable to deliver'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'The order returns to the available list and this failed attempt '
            'is logged. Orders are capped at 5 failed delivery attempts.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            maxLength: Validators.maxReasonLength,
            decoration: InputDecoration(
              labelText: 'Reason',
              hintText: 'Customer unavailable, wrong address...',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: _submit,
          child: const Text('Return order'),
        ),
      ],
    );
  }
}
