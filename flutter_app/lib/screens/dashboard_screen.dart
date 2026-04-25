import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/auth_flow_visualizer.dart';

class DashboardScreen extends StatefulWidget {
  final AuthService authService;

  const DashboardScreen({super.key, required this.authService});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _showDebug = false;

  @override
  void initState() {
    super.initState();
    widget.authService.setDebugMode(true);
  }

  Future<void> _logout() async {
    await widget.authService.logout();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.authService;
    final keys = auth.keys;

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('ZKP Auth', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            icon: Icon(_showDebug ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _showDebug = !_showDebug),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: _logout,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusCard(),
            const SizedBox(height: 16),
            _InfoCard(keys: keys, auth: auth),
            const SizedBox(height: 16),
            const AuthFlowVisualizer(),
            if (_showDebug) ...[
              const SizedBox(height: 16),
              DebugValuesCard(auth: auth),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.check_circle, color: Colors.green, size: 32),
          ),
          const SizedBox(width: 16),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Authenticated', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Text('ZKP Proof Verified', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final Map<String, String>? keys;
  final AuthService auth;

  const _InfoCard({required this.keys, required this.auth});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Cryptographic Keys', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _InfoRow('Status', keys != null ? 'Stored Securely' : 'Not Generated'),
          _InfoRow('Public Key', keys != null ? '${auth.publicKey.toString().substring(0, 20)}...' : '-'),
          _InfoRow('Protocol', 'Schnorr ZKP'),
          _InfoRow('Security', '256-bit'),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          Text(value, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}

class DebugValuesCard extends StatelessWidget {
  final AuthService auth;

  const DebugValuesCard({required this.auth});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bug_report, color: Colors.orange, size: 20),
              SizedBox(width: 8),
              Text('Debug Values', style: TextStyle(color: Colors.orange, fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          Text('Session ID: ${auth.sessionId ?? '-'}', style: const TextStyle(color: Colors.white54, fontSize: 10, fontFamily: 'monospace')),
          Text('Nonce: ${auth.nonce ?? '-'}', style: const TextStyle(color: Colors.white54, fontSize: 10, fontFamily: 'monospace')),
          Text('Private Key: ${auth.privateKey?.toString() ?? '-'}', style: const TextStyle(color: Colors.white54, fontSize: 10, fontFamily: 'monospace')),
          Text('Public Key: ${auth.publicKey?.toString() ?? '-'}', style: const TextStyle(color: Colors.white54, fontSize: 10, fontFamily: 'monospace')),
        ],
      ),
    );
  }
}