import 'package:flutter/material.dart';

import '../core/utils/nim_parser.dart';

class ManualNimScreen extends StatefulWidget {
  const ManualNimScreen({super.key});

  @override
  State<ManualNimScreen> createState() => _ManualNimScreenState();
}

class _ManualNimScreenState extends State<ManualNimScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(NimParser.sanitize(_controller.text));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Input NIM manual')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Masukkan NIM dari KTM untuk mencatat kehadiran.',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _controller,
                autofocus: false,
                keyboardType: TextInputType.number,
                maxLength: 15,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                validator: (value) {
                  final nim = NimParser.sanitize(value ?? '');
                  return NimParser.isValid(nim)
                      ? null
                      : 'NIM harus berupa 8–15 digit angka.';
                },
                decoration: const InputDecoration(
                  labelText: 'Nomor Induk Mahasiswa',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.how_to_reg),
                label: const Text('Catat hadir'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
