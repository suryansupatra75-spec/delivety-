import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/vehicle_illustration.dart';
import 'tracking_screen.dart';

class VehicleQuoteScreen extends StatefulWidget {
  const VehicleQuoteScreen({
    super.key,
    required this.apiClient,
    required this.request,
    required this.quoteResponse,
  });

  final DropJetApiClient apiClient;
  final QuoteRequest request;
  final QuoteResponse quoteResponse;

  @override
  State<VehicleQuoteScreen> createState() => _VehicleQuoteScreenState();
}

class _VehicleQuoteScreenState extends State<VehicleQuoteScreen> {
  static const List<String> _categories = [
    'Parcel',
    'Furniture',
    'Electronics',
    'Groceries',
    'Documents',
  ];

  late QuoteRequest _request;
  late QuoteResponse _quoteResponse;
  VehicleQuote? _selectedQuote;

  PaymentMethod _paymentMethod = PaymentMethod.upi;
  final TextEditingController _promoController = TextEditingController();
  bool _promoApplied = false;
  bool _showBreakdown = false;
  bool _isBooking = false;
  bool _isRefreshingQuotes = false;

  @override
  void initState() {
    super.initState();
    _request = widget.request;
    _quoteResponse = widget.quoteResponse;
    _selectedQuote = _quoteResponse.quotes.isNotEmpty
        ? _quoteResponse.quotes.first
        : null;
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  VehicleQuote? _quoteForTier(VehicleTier tier) {
    for (final quote in _quoteResponse.quotes) {
      if (quote.tier == tier) return quote;
    }
    return null;
  }

  Future<void> _updateFilters(QuoteRequest updated) async {
    setState(() {
      _request = updated;
      _isRefreshingQuotes = true;
    });
    try {
      final response = await widget.apiClient.getQuotes(updated);
      if (!mounted) return;
      setState(() {
        _quoteResponse = response;
        final currentId = _selectedQuote?.tier.id;
        _selectedQuote = response.quotes.firstWhere(
          (q) => q.tier.id == currentId,
          orElse: () => response.quotes.first,
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isRefreshingQuotes = false);
      }
    }
  }

  void _applyPromoCode() {
    final code = _promoController.text.trim().toUpperCase();
    if (code == 'DROPJET20') {
      setState(() => _promoApplied = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('DROPJET20 applied: 20% demo discount!'),
          backgroundColor: DropJetColors.success,
        ),
      );
    } else {
      setState(() => _promoApplied = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid promo code. Try DROPJET20'),
          backgroundColor: DropJetColors.danger,
        ),
      );
    }
  }

  double _payableTotal(VehicleQuote quote) {
    return _promoApplied ? quote.total * 0.8 : quote.total;
  }

  Future<void> _bookSelected() async {
    final quote = _selectedQuote;
    if (quote == null) return;

    setState(() => _isBooking = true);
    try {
      final order = await widget.apiClient.createOrder(
        request: _request,
        selectedQuote: quote,
        customerName: _request.receiverName ?? 'DropJet Customer',
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => TrackingScreen(
            apiClient: widget.apiClient,
            initialOrder: order,
          ),
        ),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Booking failed: $err'),
          backgroundColor: DropJetColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isBooking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final quotes = _quoteResponse.quotes;
    final bestValueId = quotes.isNotEmpty
        ? quotes.reduce((a, b) => a.total <= b.total ? a : b).tier.id
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Vehicle'),
      ),
      body: Column(
        children: [
          _buildRouteHeader(),
          _buildQuickFilterBar(),
          if (_isRefreshingQuotes) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: VehicleTier.values.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final tier = VehicleTier.values[index];
                final quote = _quoteForTier(tier);
                final isOverweight = quote == null;
                final isSelected = _selectedQuote?.tier == tier;
                final isBestValue = tier.id == bestValueId;

                return _VehicleTierCard(
                  tier: tier,
                  quote: quote,
                  displayTotal: quote != null ? _payableTotal(quote) : null,
                  isSelected: isSelected,
                  isOverweight: isOverweight,
                  isBestValue: isBestValue,
                  onTap: isOverweight
                      ? null
                      : () => setState(() => _selectedQuote = quote),
                );
              },
            ),
          ),
          if (_selectedQuote != null) _buildBottomBar(_selectedQuote!),
        ],
      ),
    );
  }

  Widget _buildRouteHeader() {
    final firstQuote =
        _quoteResponse.quotes.isNotEmpty ? _quoteResponse.quotes.first : null;
    final surge = firstQuote?.surgeMultiplier ?? _request.surgeMultiplier;
    final durationMin = firstQuote?.estimatedTripMinutes ?? 18;
    final isPeak = surge > 1.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: DropJetColors.card,
        border: Border(bottom: BorderSide(color: DropJetColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_request.pickup.name} → ${_request.dropoff.name}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: DropJetColors.deepSlate,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${_quoteResponse.distanceKm.toStringAsFixed(1)} km · ~$durationMin min',
                style: DropJetTextStyles.etaTabular,
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isPeak
                      ? DropJetColors.accentSoft
                      : DropJetColors.successSoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isPeak
                      ? '${surge.toStringAsFixed(1)}x Peak'
                      : '${surge.toStringAsFixed(1)}x Normal',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isPeak
                        ? DropJetColors.deepSlate
                        : DropJetColors.success,
                  ),
                ),
              ),
              if (_quoteResponse.isOfflineFallback)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: DropJetColors.accentSoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Offline Demo',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: DropJetColors.deepSlate,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: DropJetColors.surface,
        border: Border(bottom: BorderSide(color: DropJetColors.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...[5, 20, 100, 500].map(
              (kg) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text('$kg kg'),
                  selected: _request.weightKg.round() == kg,
                  onSelected: (_) => _updateFilters(
                    _request.copyWith(weightKg: kg.toDouble()),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                label: const Text('Fragile'),
                selected: _request.isFragile,
                onSelected: (v) =>
                    _updateFilters(_request.copyWith(isFragile: v)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                label: const Text('Helper'),
                selected: _request.needsHelper,
                onSelected: (v) =>
                    _updateFilters(_request.copyWith(needsHelper: v)),
              ),
            ),
            PopupMenuButton<String>(
              initialValue: _request.itemCategory,
              onSelected: (cat) =>
                  _updateFilters(_request.copyWith(itemCategory: cat)),
              itemBuilder: (_) => _categories
                  .map((c) => PopupMenuItem(value: c, child: Text(c)))
                  .toList(),
              child: Chip(
                avatar: const Icon(Icons.inventory_2_outlined, size: 16),
                label: Text(_request.itemCategory),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(VehicleQuote quote) {
    final b = quote.breakdown;
    final payable = _payableTotal(quote);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      decoration: const BoxDecoration(
        color: DropJetColors.card,
        border: Border(top: BorderSide(color: DropJetColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Compact Payment & Promo row
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<PaymentMethod>(
                  initialValue: _paymentMethod,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Pay via',
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: PaymentMethod.values
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(m.label,
                              style: const TextStyle(fontSize: 13)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _paymentMethod = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _promoController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: 'DROPJET20',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    suffixIcon: TextButton(
                      onPressed: _applyPromoCode,
                      child: Text(
                        _promoApplied ? 'Applied' : 'Apply',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _promoApplied
                              ? DropJetColors.success
                              : DropJetColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _showBreakdown = !_showBreakdown),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Fare Breakdown (${quote.tier.displayName})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DropJetColors.primary,
                  ),
                ),
                Icon(
                  _showBreakdown
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_up,
                  color: DropJetColors.primary,
                ),
              ],
            ),
          ),
          if (_showBreakdown) ...[
            const SizedBox(height: 8),
            _BreakdownLine('Base Fare', b.baseFare),
            _BreakdownLine(
              'Distance (${quote.distanceKm.toStringAsFixed(1)} km × ₹${b.perKmRate.toStringAsFixed(0)})',
              b.distanceFare,
            ),
            if (b.weightSurcharge > 0)
              _BreakdownLine('Weight Surcharge', b.weightSurcharge),
            if (b.helperFee > 0) _BreakdownLine('Helper Fee', b.helperFee),
            if (b.fragileHandlingFee > 0)
              _BreakdownLine('Fragile Handling', b.fragileHandlingFee),
            _BreakdownLine('Platform Fee (5%)', b.platformFee),
            _BreakdownLine('GST (18%)', b.gst),
            if (_promoApplied)
              _BreakdownLine('Promo (DROPJET20 -20%)', -(quote.total * 0.2)),
            const Divider(height: 12),
          ],
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _isBooking ? null : _bookSelected,
            child: _isBooking
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Book DropJet · ₹${payable.toStringAsFixed(0)}',
                  ),
          ),
        ],
      ),
    );
  }
}

class _VehicleTierCard extends StatelessWidget {
  const _VehicleTierCard({
    required this.tier,
    required this.quote,
    required this.displayTotal,
    required this.isSelected,
    required this.isOverweight,
    required this.isBestValue,
    required this.onTap,
  });

  final VehicleTier tier;
  final VehicleQuote? quote;
  final double? displayTotal;
  final bool isSelected;
  final bool isOverweight;
  final bool isBestValue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isOverweight ? 0.45 : 1.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? DropJetColors.primaryTint : DropJetColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? DropJetColors.primary : DropJetColors.border,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              VehicleIllustration(
                tier: tier,
                isSelected: isSelected,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          tier.displayName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: DropJetColors.deepSlate,
                          ),
                        ),
                        if (isBestValue && !isOverweight)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: DropJetColors.successSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Best Value',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: DropJetColors.success,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${tier.etaMinutes} mins away · Up to ${tier.maxWeightKg} kg',
                      style: DropJetTextStyles.etaTabular,
                    ),
                    Text(
                      tier.dimensions,
                      style: const TextStyle(
                        fontSize: 11,
                        color: DropJetColors.slateMuted,
                      ),
                    ),
                    if (isOverweight) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Overweight (>${tier.maxWeightKg} kg)',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: DropJetColors.danger,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (displayTotal != null)
                Text(
                  '₹${displayTotal!.toStringAsFixed(0)}',
                  style: DropJetTextStyles.fareTabular,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BreakdownLine extends StatelessWidget {
  const _BreakdownLine(this.label, this.amount);

  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: DropJetColors.slateMuted,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: DropJetTextStyles.etaTabular.copyWith(
              color: DropJetColors.deepSlate,
            ),
          ),
        ],
      ),
    );
  }
}
