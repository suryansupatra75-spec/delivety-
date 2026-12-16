import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/route_map_preview.dart';
import 'vehicle_quote_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.apiClient,
  });

  final DropJetApiClient apiClient;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  LocationPoint _pickup = PresetLocations.all[0];
  LocationPoint _dropoff = PresetLocations.all[1];
  final List<LocationPoint> _stops = [];

  final _receiverNameController = TextEditingController();
  final _receiverPhoneController = TextEditingController();

  bool _showReceiverDetails = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _receiverNameController.dispose();
    _receiverPhoneController.dispose();
    super.dispose();
  }

  void _swapLocations() {
    setState(() {
      final temp = _pickup;
      _pickup = _dropoff;
      _dropoff = temp;
    });
  }

  Future<void> _pickLocation({
    required bool isPickup,
    bool isStop = false,
  }) async {
    final customController = TextEditingController();
    final selected = await showModalBottomSheet<LocationPoint>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DropJetColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            20,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isStop
                      ? 'Add Intermediate Stop'
                      : isPickup
                          ? 'Select Pickup Location'
                          : 'Select Dropoff Location',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: DropJetColors.deepSlate,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isPickup)
                      ActionChip(
                        avatar: const Icon(
                          Icons.my_location_rounded,
                          size: 16,
                          color: DropJetColors.primary,
                        ),
                        label: const Text('Use Current GPS'),
                        backgroundColor: DropJetColors.primaryTint,
                        onPressed: () =>
                            Navigator.of(ctx).pop(PresetLocations.currentGps),
                      ),
                    ...PresetLocations.saved.map(
                      (saved) => ActionChip(
                        avatar: Icon(
                          saved.tag == 'Home'
                              ? Icons.home_rounded
                              : saved.tag == 'Warehouse'
                                  ? Icons.warehouse_rounded
                                  : Icons.business_rounded,
                          size: 16,
                          color: DropJetColors.deepSlate,
                        ),
                        label: Text(saved.name),
                        onPressed: () => Navigator.of(ctx).pop(saved),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: customController,
                  decoration: InputDecoration(
                    hintText: 'Enter custom address (optional)',
                    suffixIcon: IconButton(
                      icon: const Icon(
                        Icons.check_circle,
                        color: DropJetColors.primary,
                      ),
                      onPressed: () {
                        final text = customController.text.trim();
                        if (text.isNotEmpty) {
                          Navigator.of(ctx).pop(
                            LocationPoint(
                              name: text,
                              address: '$text, Bengaluru',
                              lat: isPickup ? 12.9716 : 12.9352,
                              lng: isPickup ? 77.5946 : 77.6245,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Popular Hubs',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DropJetColors.slateMuted,
                  ),
                ),
                const SizedBox(height: 6),
                ...PresetLocations.all.map(
                  (loc) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.location_on_outlined,
                      color: isPickup
                          ? DropJetColors.success
                          : DropJetColors.accent,
                    ),
                    title: Text(
                      loc.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      loc.address,
                      style: const TextStyle(
                        fontSize: 12,
                        color: DropJetColors.slateMuted,
                      ),
                    ),
                    onTap: () => Navigator.of(ctx).pop(loc),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() {
        if (isStop) {
          _stops.add(selected);
        } else if (isPickup) {
          _pickup = selected;
        } else {
          _dropoff = selected;
        }
      });
    }
  }

  Future<void> _fetchQuotes() async {
    setState(() => _isLoading = true);
    try {
      final request = QuoteRequest(
        pickup: _pickup,
        dropoff: _dropoff,
        stops: List.unmodifiable(_stops),
        weightKg: 5,
        receiverName: _receiverNameController.text.trim().isEmpty
            ? null
            : _receiverNameController.text.trim(),
        receiverPhone: _receiverPhoneController.text.trim().isEmpty
            ? null
            : _receiverPhoneController.text.trim(),
      );
      final response = await widget.apiClient.getQuotes(request);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VehicleQuoteScreen(
            apiClient: widget.apiClient,
            request: request,
            quoteResponse: response,
          ),
        ),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not fetch quotes: $err'),
          backgroundColor: DropJetColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: DropJetColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DropJet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DropJetColors.deepSlate,
                  ),
                ),
                Text(
                  'Deliver Anything Fast',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: DropJetColors.slateMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            RouteMapPreview(
              pickup: _pickup,
              dropoff: _dropoff,
              stops: _stops,
              showNearbyDrivers: true,
              height: 210,
            ),
            const SizedBox(height: 14),
            _buildSavedHubsRow(),
            const SizedBox(height: 12),
            _buildRouteCard(),
            const SizedBox(height: 12),
            _buildOptionalReceiverCard(),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _fetchQuotes,
              child: _isLoading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text('See Vehicles & Prices'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedHubsRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          const Text(
            'Drop to:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DropJetColors.slateMuted,
            ),
          ),
          const SizedBox(width: 8),
          ...PresetLocations.saved.map(
            (hub) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(hub.name),
                backgroundColor: _dropoff.name == hub.name
                    ? DropJetColors.primaryTint
                    : DropJetColors.card,
                side: BorderSide(
                  color: _dropoff.name == hub.name
                      ? DropJetColors.primary
                      : DropJetColors.border,
                ),
                onPressed: () => setState(() => _dropoff = hub),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _LocationRow(
                        dotColor: DropJetColors.success,
                        label: 'PICKUP',
                        title: _pickup.name,
                        subtitle: _pickup.address,
                        onTap: () => _pickLocation(isPickup: true),
                      ),
                      if (_stops.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(),
                        ),
                        ..._stops.asMap().entries.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: DropJetColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Stop ${entry.key + 1}: ${entry.value.name}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: DropJetColors.deepSlate,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.close, size: 16),
                                      onPressed: () => setState(
                                          () => _stops.removeAt(entry.key)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(),
                      ),
                      _LocationRow(
                        dotColor: DropJetColors.accent,
                        label: 'DROPOFF',
                        title: _dropoff.name,
                        subtitle: _dropoff.address,
                        onTap: () => _pickLocation(isPickup: false),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Swap pickup and dropoff',
                  onPressed: _swapLocations,
                  icon: const Icon(
                    Icons.swap_vert_rounded,
                    color: DropJetColors.primary,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: DropJetColors.primaryTint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _pickLocation(isPickup: false, isStop: true),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Add Stop'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionalReceiverCard() {
    return Card(
      child: Column(
        children: [
          ListTile(
            dense: true,
            leading: const Icon(
              Icons.person_outline_rounded,
              color: DropJetColors.primary,
            ),
            title: const Text(
              'Receiver Details (Optional)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            trailing: Icon(
              _showReceiverDetails
                  ? Icons.keyboard_arrow_up
                  : Icons.keyboard_arrow_down,
            ),
            onTap: () =>
                setState(() => _showReceiverDetails = !_showReceiverDetails),
          ),
          if (_showReceiverDetails)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  TextField(
                    controller: _receiverNameController,
                    decoration: const InputDecoration(
                      labelText: 'Receiver Name',
                      hintText: 'e.g. Ananya Rao',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _receiverPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Receiver Phone',
                      hintText: 'e.g. +91-9876543210',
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

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.dotColor,
    required this.label,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color dotColor;
  final String label;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: DropJetColors.slateMuted,
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: DropJetColors.deepSlate,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: DropJetColors.slateMuted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: DropJetColors.slateMuted,
          ),
        ],
      ),
    );
  }
}
