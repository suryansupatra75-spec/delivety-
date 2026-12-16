import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/delivery_models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/route_map_preview.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({
    super.key,
    required this.apiClient,
    required this.initialOrder,
  });

  final DropJetApiClient apiClient;
  final DeliveryOrder initialOrder;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  static const List<OrderStatus> _pipelineSteps = [
    OrderStatus.searchingDriver,
    OrderStatus.driverAssigned,
    OrderStatus.arrivedAtPickup,
    OrderStatus.pickupVerified,
    OrderStatus.inTransit,
    OrderStatus.delivered,
  ];

  late DeliveryOrder _order;
  bool _isBusy = false;
  int _driverRating = 0;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;
  }

  double _progressForStatus(OrderStatus status) {
    return switch (status) {
      OrderStatus.searchingDriver => 0.0,
      OrderStatus.driverAssigned => 0.08,
      OrderStatus.arrivedAtPickup => 0.15,
      OrderStatus.pickupVerified => 0.25,
      OrderStatus.inTransit => 0.65,
      OrderStatus.delivered => 1.0,
      OrderStatus.cancelled => 0.0,
    };
  }

  String _etaLabelForStatus(OrderStatus status) {
    return switch (status) {
      OrderStatus.searchingDriver => 'Matching nearby driver...',
      OrderStatus.driverAssigned =>
        'Arriving in ${_order.vehicleType.etaMinutes} min',
      OrderStatus.arrivedAtPickup => 'Driver at pickup point',
      OrderStatus.pickupVerified => 'Loaded · Starting trip',
      OrderStatus.inTransit => 'Arriving at dropoff in 8 min',
      OrderStatus.delivered => 'Delivered safely',
      OrderStatus.cancelled => 'Order cancelled',
    };
  }

  Future<void> _refreshOrder() async {
    setState(() => _isBusy = true);
    try {
      final latest = await widget.apiClient.getOrder(_order.id);
      if (mounted) {
        setState(() => _order = latest);
      }
    } catch (_) {
      // Ignore transient refresh errors.
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  void _simulateNextStep() {
    final updated = widget.apiClient.advanceSimulatedOrder(_order.id);
    setState(() => _order = updated);
  }

  Future<void> _cancelOrder() async {
    setState(() => _isBusy = true);
    try {
      final cancelled = await widget.apiClient.cancelOrder(_order.id);
      if (mounted) {
        setState(() => _order = cancelled);
      }
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cannot cancel order: $err'),
          backgroundColor: DropJetColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  void _showCallSheet(DriverInfo driver) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: DropJetColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Call ${driver.name}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: DropJetColors.deepSlate,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              driver.phone,
              style: DropJetTextStyles.etaTabular.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Dialing ${driver.phone}...')),
                );
              },
              icon: const Icon(Icons.call_rounded),
              label: const Text('Start Call'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareLiveLink() async {
    final link = 'https://dropjet.app/track/${_order.id}';
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Tracking link copied: $link'),
        backgroundColor: DropJetColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCancelled = _order.status == OrderStatus.cancelled;
    final isDelivered = _order.status == OrderStatus.delivered;

    return Scaffold(
      appBar: AppBar(
        title: Text('Order ${_order.id}'),
        actions: [
          if (!_order.isSimulated)
            IconButton(
              tooltip: 'Refresh status',
              onPressed: _isBusy ? null : _refreshOrder,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            RouteMapPreview(
              pickup: _order.pickup,
              dropoff: _order.dropoff,
              driverProgress: _progressForStatus(_order.status),
              etaLabel: _etaLabelForStatus(_order.status),
              height: 190,
            ),
            const SizedBox(height: 12),
            _buildRouteSummaryCard(),
            const SizedBox(height: 12),
            _buildOtpRow(),
            const SizedBox(height: 12),
            if (_order.driver != null) ...[
              _buildDriverCard(_order.driver!),
              const SizedBox(height: 12),
            ],
            if (isDelivered) ...[
              _buildPodAndRatingCard(),
              const SizedBox(height: 12),
            ],
            if (isCancelled)
              _buildCancelledBanner()
            else
              _buildStatusStepper(),
            const SizedBox(height: 16),
            if (_order.isSimulated && !_order.status.isTerminal) ...[
              ElevatedButton.icon(
                onPressed: _simulateNextStep,
                icon: const Icon(Icons.fast_forward_rounded),
                label: const Text('Simulate Next Step'),
              ),
              const SizedBox(height: 12),
            ],
            if (_order.status.isPrePickup)
              OutlinedButton(
                onPressed: _isBusy ? null : _cancelOrder,
                style: OutlinedButton.styleFrom(
                  foregroundColor: DropJetColors.danger,
                  side: const BorderSide(color: DropJetColors.danger),
                ),
                child: const Text('Cancel Order'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteSummaryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_order.pickup.name} → ${_order.dropoff.name}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: DropJetColors.deepSlate,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_order.vehicleType.displayName} · ${_order.quote.distanceKm.toStringAsFixed(1)} km',
                    style: DropJetTextStyles.etaTabular,
                  ),
                ],
              ),
            ),
            Text(
              '₹${_order.quote.total.toStringAsFixed(0)}',
              style: DropJetTextStyles.fareTabular,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpRow() {
    return Row(
      children: [
        Expanded(
          child: _OtpCard(
            title: 'PICKUP OTP',
            otp: _order.pickupOtp,
            isActive: _order.status.isPrePickup,
            helper: 'Share at pickup',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _OtpCard(
            title: 'DELIVERY OTP',
            otp: _order.deliveryOtp,
            isActive: _order.status == OrderStatus.pickupVerified ||
                _order.status == OrderStatus.inTransit,
            helper: 'Share on delivery',
          ),
        ),
      ],
    );
  }

  Widget _buildDriverCard(DriverInfo driver) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: DropJetColors.primaryTint,
                  child: Text(
                    driver.name.isNotEmpty ? driver.name[0] : 'D',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: DropJetColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            driver.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DropJetColors.deepSlate,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: DropJetColors.accentSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${driver.rating.toStringAsFixed(1)} ★',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: DropJetColors.deepSlate,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${driver.vehicleType.displayName} · ${driver.vehicleNumber}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: DropJetColors.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showCallSheet(driver),
                    icon: const Icon(Icons.call_rounded, size: 18),
                    label: const Text('Call Driver'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _shareLiveLink,
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share Live Link'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPodAndRatingCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: DropJetColors.successSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: DropJetColors.success,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Photo Proof of Delivery (POD)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: DropJetColors.deepSlate,
                        ),
                      ),
                      Text(
                        'Parcel handed over & OTP verified',
                        style: TextStyle(
                          fontSize: 12,
                          color: DropJetColors.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            const Text(
              'Rate your DropJet Partner',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: DropJetColors.deepSlate,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: List.generate(5, (index) {
                final star = index + 1;
                return IconButton(
                  tooltip: 'Rate $star stars',
                  onPressed: () => setState(() => _driverRating = star),
                  icon: Icon(
                    star <= _driverRating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: DropJetColors.accent,
                    size: 28,
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusStepper() {
    final currentIdx = _pipelineSteps.indexOf(_order.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Live Order Status',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: DropJetColors.deepSlate,
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(_pipelineSteps.length, (i) {
              final step = _pipelineSteps[i];
              final isCompleted = i < currentIdx;
              final isCurrent = i == currentIdx;
              final dotColor = isCompleted || isCurrent
                  ? DropJetColors.primary
                  : DropJetColors.border;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      isCompleted
                          ? Icons.check_circle_rounded
                          : isCurrent
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                      color: dotColor,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      step.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            isCurrent ? FontWeight.w700 : FontWeight.w500,
                        color: isCompleted || isCurrent
                            ? DropJetColors.deepSlate
                            : DropJetColors.slateMuted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildCancelledBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DropJetColors.dangerSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DropJetColors.danger),
      ),
      child: const Row(
        children: [
          Icon(Icons.cancel_rounded, color: DropJetColors.danger),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Order Cancelled',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: DropJetColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpCard extends StatelessWidget {
  const _OtpCard({
    required this.title,
    required this.otp,
    required this.isActive,
    required this.helper,
  });

  final String title;
  final String otp;
  final bool isActive;
  final String helper;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isActive ? DropJetColors.accentSoft : DropJetColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? DropJetColors.accent : DropJetColors.border,
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: DropJetColors.slateMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            otp,
            style: DropJetTextStyles.otpDisplay,
          ),
          const SizedBox(height: 2),
          Text(
            helper,
            style: const TextStyle(
              fontSize: 11,
              color: DropJetColors.slateMuted,
            ),
          ),
        ],
      ),
    );
  }
}
