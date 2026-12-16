import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';

class DriverScreen extends StatefulWidget {
  const DriverScreen({
    super.key,
    required this.apiClient,
  });

  final DropJetApiClient apiClient;

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> {
  bool _isOnline = true;
  bool _isBusy = false;
  DeliveryOrder? _activeOrder;
  int _tripsToday = 4;
  double _earningsToday = 1240;

  @override
  void initState() {
    super.initState();
    _activeOrder = widget.apiClient.latestActiveOrder;
  }

  Future<void> _acceptDemoJob() async {
    setState(() => _isBusy = true);
    try {
      final job = await widget.apiClient.createDemoDriverJob();
      if (mounted) {
        setState(() => _activeOrder = job);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _runAction(Future<DeliveryOrder> Function() action) async {
    setState(() => _isBusy = true);
    try {
      final updated = await action();
      if (!mounted) return;
      setState(() {
        _activeOrder = updated;
        if (updated.status == OrderStatus.delivered) {
          _tripsToday += 1;
          _earningsToday += (updated.quote.total * 0.8).roundToDouble();
        }
      });
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$err'),
          backgroundColor: DropJetColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _promptOtp({
    required String title,
    required String hintOtp,
    required Future<DeliveryOrder> Function(String otp) onSubmit,
  }) async {
    final controller = TextEditingController();
    final otp = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Demo hint OTP: $hintOtp',
              style: const TextStyle(
                fontSize: 12,
                color: DropJetColors.slateMuted,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(
                hintText: '4-digit OTP',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Verify'),
          ),
        ],
      ),
    );

    if (otp != null && otp.isNotEmpty) {
      await _runAction(() => onSubmit(otp));
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeOrder;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DropJet Partner'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              backgroundColor: _isOnline
                  ? DropJetColors.successSoft
                  : DropJetColors.border,
              label: Text(
                _isOnline ? 'Online' : 'Offline',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _isOnline
                      ? DropJetColors.success
                      : DropJetColors.slateMuted,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildOnlineCard(),
            const SizedBox(height: 12),
            _buildSummaryRow(),
            const SizedBox(height: 16),
            if (active == null)
              _buildEmptyJobCard()
            else
              _buildActiveJobCard(active),
          ],
        ),
      ),
    );
  }

  Widget _buildOnlineCard() {
    return Card(
      child: SwitchListTile(
        title: const Text(
          'Accepting Deliveries',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: DropJetColors.deepSlate,
          ),
        ),
        subtitle: Text(
          _isOnline
              ? 'You are visible to nearby DropJet customers'
              : 'Go online to receive dispatch requests',
          style: const TextStyle(fontSize: 12, color: DropJetColors.slateMuted),
        ),
        activeThumbColor: DropJetColors.success,
        value: _isOnline,
        onChanged: (v) => setState(() => _isOnline = v),
      ),
    );
  }

  Widget _buildSummaryRow() {
    return Row(
      children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Today's Earnings",
                    style: TextStyle(
                      fontSize: 12,
                      color: DropJetColors.slateMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹${_earningsToday.toStringAsFixed(0)}',
                    style: DropJetTextStyles.fareTabular,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Completed Trips',
                    style: TextStyle(
                      fontSize: 12,
                      color: DropJetColors.slateMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$_tripsToday trips',
                    style: DropJetTextStyles.fareTabular,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyJobCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(
              Icons.local_shipping_outlined,
              size: 44,
              color: DropJetColors.primary,
            ),
            const SizedBox(height: 10),
            const Text(
              'No Active Delivery Job',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: DropJetColors.deepSlate,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Book an order in the Customer tab or load a demo dispatch job.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: DropJetColors.slateMuted),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: (!_isOnline || _isBusy) ? null : _acceptDemoJob,
              child: const Text('Accept Demo Job'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveJobCard(DeliveryOrder order) {
    final payout = (order.quote.total * 0.8).toStringAsFixed(0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Job ${order.id}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: DropJetColors.deepSlate,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: DropJetColors.primaryTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    order.status.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: DropJetColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${order.pickup.name} → ${order.dropoff.name}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: DropJetColors.deepSlate,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${order.vehicleType.displayName} · Est. Payout ₹$payout',
              style: DropJetTextStyles.etaTabular,
            ),
            const Divider(height: 24),
            _buildWorkflowButton(order),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkflowButton(DeliveryOrder order) {
    if (order.status == OrderStatus.driverAssigned) {
      return ElevatedButton(
        onPressed: _isBusy
            ? null
            : () => _runAction(() => widget.apiClient.driverArrived(order.id)),
        child: const Text('Arrived at Pickup'),
      );
    }

    if (order.status == OrderStatus.arrivedAtPickup) {
      return ElevatedButton(
        onPressed: _isBusy
            ? null
            : () => _promptOtp(
                  title: 'Enter 4-Digit Pickup OTP',
                  hintOtp: order.pickupOtp,
                  onSubmit: (otp) =>
                      widget.apiClient.verifyPickup(order.id, otp),
                ),
        child: const Text('Enter 4-Digit Pickup OTP'),
      );
    }

    if (order.status == OrderStatus.pickupVerified) {
      return ElevatedButton(
        onPressed: _isBusy
            ? null
            : () => _runAction(() => widget.apiClient.startTransit(order.id)),
        child: const Text('Start Transit'),
      );
    }

    if (order.status == OrderStatus.inTransit) {
      return ElevatedButton(
        onPressed: _isBusy
            ? null
            : () => _promptOtp(
                  title: 'Enter 4-Digit Delivery OTP',
                  hintOtp: order.deliveryOtp,
                  onSubmit: (otp) =>
                      widget.apiClient.completeDelivery(order.id, otp),
                ),
        child: const Text('Enter 4-Digit Delivery OTP'),
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DropJetColors.successSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            order.status == OrderStatus.delivered
                ? 'Delivery Completed! Payout credited.'
                : 'Order ${order.status.label}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: DropJetColors.success,
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _isBusy ? null : _acceptDemoJob,
          child: const Text('Accept Next Demo Job'),
        ),
      ],
    );
  }
}
