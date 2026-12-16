import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/vehicle_illustration.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    required this.apiClient,
  });

  final DropJetApiClient apiClient;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  AdminMetrics? _metrics;
  List<FleetDriver> _drivers = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait<dynamic>([
        widget.apiClient.getAdminMetrics(),
        widget.apiClient.getDrivers(),
      ]);
      if (!mounted) return;
      setState(() {
        _metrics = results[0] as AdminMetrics;
        _drivers = results[1] as List<FleetDriver>;
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _metrics;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin & Fleet'),
        actions: [
          IconButton(
            tooltip: 'Refresh analytics',
            onPressed: _isLoading ? null : _loadDashboard,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDashboard,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_isLoading && metrics == null)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (metrics != null) ...[
                _buildKpiGrid(metrics),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Live Fleet Roster',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: DropJetColors.deepSlate,
                      ),
                    ),
                    Text(
                      '${_drivers.length} drivers',
                      style: DropJetTextStyles.etaTabular,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ..._drivers.map(_buildDriverTile),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiGrid(AdminMetrics metrics) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Total Orders',
                value: '${metrics.totalOrders}',
                accentColor: DropJetColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: 'Active',
                value: '${metrics.activeOrders}',
                accentColor: DropJetColors.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Completed',
                value: '${metrics.completedOrders}',
                accentColor: DropJetColors.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: 'Revenue',
                value: '₹${metrics.revenue.toStringAsFixed(0)}',
                accentColor: DropJetColors.deepSlate,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDriverTile(FleetDriver driver) {
    final badgeColor = !driver.online
        ? DropJetColors.border
        : driver.available
            ? DropJetColors.successSoft
            : DropJetColors.accentSoft;
    final badgeTextColor = !driver.online
        ? DropJetColors.slateMuted
        : driver.available
            ? DropJetColors.success
            : DropJetColors.deepSlate;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              VehicleIllustration(tier: driver.vehicleType, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driver.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: DropJetColors.deepSlate,
                      ),
                    ),
                    const SizedBox(height: 2),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      driver.statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${driver.rating.toStringAsFixed(1)} ★',
                    style: DropJetTextStyles.etaTabular,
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

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: DropJetColors.slateMuted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: DropJetTextStyles.fareTabular.copyWith(
                fontSize: 22,
                color: accentColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
