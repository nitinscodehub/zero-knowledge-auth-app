import 'package:flutter/material.dart';

class AuthFlowVisualizer extends StatelessWidget {
  final int currentStep;

  const AuthFlowVisualizer({super.key, this.currentStep = 4});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Text(
            'ZKP Protocol Visualization',
            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StepBox('1', 'Register', currentStep >= 1),
              _Arrow(),
              _StepBox('2', 'Challenge', currentStep >= 2),
              _Arrow(),
              _StepBox('3', 'Prove', currentStep >= 3),
              _Arrow(),
              _StepBox('4', 'Verify', currentStep >= 4),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'g^s ≡ t × y^c (mod p)',
            style: TextStyle(color: Color(0xFF00D9FF), fontSize: 12, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }
}

class _StepBox extends StatelessWidget {
  final String num;
  final String label;
  final bool active;

  const _StepBox(this.num, this.label, this.active);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: active ? const Color(0xFF00D9FF) : Colors.grey,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(num, style: const TextStyle(color: Color(0xFF1A1A2E), fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: active ? Colors.white : Colors.grey, fontSize: 10)),
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Icon(Icons.arrow_forward, color: Colors.white38, size: 20);
  }
}