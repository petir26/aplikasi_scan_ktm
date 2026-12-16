import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/utils/nim_parser.dart';

const _iosBackground = Color(0xFFF2F2F7);
const _iosCard = Color(0xFFFFFFFF);
const _iosSeparator = Color(0xFFC6C6C8);
const _iosAccent = Color(0xFF007AFF);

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
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _iosBackground,
    body: CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: const Text(
            'Input NIM',
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          previousPageTitle: 'Scan',
          backgroundColor: _iosBackground.withValues(alpha: 0.92),
          border: const Border(
            bottom: BorderSide(color: _iosSeparator, width: 0.5),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Masukkan NIM mahasiswa sesuai yang tertera pada KTM.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF6C6C70),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    decoration: BoxDecoration(
                      color: _iosCard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: TextFormField(
                      controller: _controller,
                      autofocus: false,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      maxLength: 15,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                        color: Colors.black,
                      ),
                      validator: (value) => NimParser.isValid(value ?? '')
                          ? null
                          : 'NIM harus berupa 8–15 digit angka.',
                      decoration: const InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        hintText: 'Nomor Induk Mahasiswa',
                        hintStyle: TextStyle(
                          color: Color(0xFFC7C7CC),
                          fontWeight: FontWeight.w400,
                        ),
                        prefixIcon: Icon(
                          CupertinoIcons.creditcard,
                          size: 20,
                          color: _iosAccent,
                        ),
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _iosAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.checkmark, size: 19),
                          SizedBox(width: 8),
                          Text(
                            'Catat Kehadiran',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
