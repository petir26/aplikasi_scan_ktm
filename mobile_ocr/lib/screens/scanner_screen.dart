import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/utils/nim_parser.dart';
import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import 'attendance_list_screen.dart';
import 'manual_nim_screen.dart';

const _scannerBackground = Color(0xFF17201E);
const _scannerAccent = Color(0xFF79B6AA);

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, required this.session});
  final PresensiSession session;
  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _attendance = AttendanceRepository();
  bool _busy = false, _torchOn = false;
  int _count = 0;
  String? _message;
  Color _messageColor = Colors.white;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    try {
      final records = await _attendance.getRecords(widget.session.localId);
      if (mounted) setState(() => _count = records.length);
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Jumlah hadir belum dapat dimuat: $error';
          _messageColor = Colors.orangeAccent;
        });
      }
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || !widget.session.isActive) return;
    for (final barcode in capture.barcodes) {
      final nim = barcode.rawValue;
      if (nim == null || nim.isEmpty) continue;
      if (!NimParser.isValid(nim)) {
        setState(() {
          _message = 'Barcode bukan NIM 8–15 digit.';
          _messageColor = Colors.orangeAccent;
        });
        return;
      }
      await _recordNim(nim);
      return;
    }
  }

  Future<void> _recordNim(
    String nim, {
    bool busyAlready = false,
    bool scannerStopped = false,
    String source = 'barcode',
  }) async {
    if (!busyAlready) {
      if (_busy) return;
      setState(() => _busy = true);
    }
    var shouldResumeScanner = scannerStopped;
    try {
      final result = await _attendance.recordNim(
        widget.session.localId,
        nim,
        source: source,
      );
      if (!mounted) return;
      if (result.isDuplicate) {
        setState(() {
          _message = 'NIM $nim sudah tercatat pada sesi ini.';
          _messageColor = Colors.amberAccent;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('NIM $nim sudah tercatat.')));
      } else {
        setState(() {
          _count++;
          _message = 'Tersimpan offline · NIM $nim';
          _messageColor = _scannerAccent;
        });
        if (!scannerStopped) await _scanner.stop();
        shouldResumeScanner = true;
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(
              Icons.check_circle,
              color: _scannerAccent,
              size: 48,
            ),
            title: const Text('NIM berhasil dicatat'),
            content: Text(
              'NIM $nim sudah masuk presensi ${widget.session.namaKelas}. Data tersimpan di perangkat dan bisa disinkronkan nanti.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Lanjut scan'),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Gagal menyimpan scan: $error';
          _messageColor = Colors.redAccent;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (shouldResumeScanner && widget.session.isActive) {
          try {
            await _scanner.start();
          } catch (_) {
            // The scanner can be disposed while this route is closing.
          }
        }
      }
    }
  }

  Future<void> _manualInput() async {
    if (_busy) return;
    setState(() => _busy = true);
    var scannerStopped = false;
    try {
      await _scanner.stop();
      scannerStopped = true;
      if (!mounted) return;
      final nim = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const ManualNimScreen()),
      );
      if (nim != null && mounted) {
        await _recordNim(
          nim,
          busyAlready: true,
          scannerStopped: true,
          source: 'manual',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Input manual gagal: $error';
          _messageColor = Colors.redAccent;
        });
      }
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
        if (scannerStopped && widget.session.isActive) {
          try {
            await _scanner.start();
          } catch (_) {
            // The scanner can be disposed while this route is closing.
          }
        }
      }
    }
  }

  Future<void> _openAttendanceList() async {
    await _scanner.stop();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AttendanceListScreen(session: widget.session),
      ),
    );
    if (mounted && widget.session.isActive) await _scanner.start();
    await _loadCount();
  }

  Future<void> _endSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Akhiri presensi?'),
        content: Text(
          'Sesi “${widget.session.namaKelas}” akan ditutup. Pemindaian baru tidak dapat ditambahkan setelah ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Lanjut scan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Akhiri sesi'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _attendance.endSession(widget.session.localId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sesi belum dapat diakhiri: $error')),
        );
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    backgroundColor: _scannerBackground,
    appBar: AppBar(
      backgroundColor: _scannerBackground,
      foregroundColor: Colors.white,
      title: Text(widget.session.namaKelas),
      actions: [
        ValueListenableBuilder<MobileScannerState>(
          valueListenable: _scanner,
          builder: (context, state, _) => IconButton(
            tooltip: 'Flash',
            onPressed: () async {
              await _scanner.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(controller: _scanner, onDetect: _onDetect),
                const _BarcodeOverlay(),
                Positioned(
                  left: 18,
                  right: 18,
                  top: 18,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .65),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Text(
                          '$_count hadir',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 24,
                  child: Text(
                    _message ?? 'Arahkan barcode KTM ke dalam bingkai',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _message == null ? Colors.white : _messageColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F7F4),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _manualInput,
                        icon: const Icon(Icons.keyboard_alt_outlined),
                        label: const Text('Input NIM'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openAttendanceList,
                        icon: const Icon(Icons.people_outline),
                        label: Text('Daftar ($_count)'),
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.center,
                  child: TextButton.icon(
                    onPressed: _endSession,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Akhiri presensi'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _BarcodeOverlay extends StatelessWidget {
  const _BarcodeOverlay();
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth * .86, height = box.maxHeight * .24;
      final rect = Rect.fromCenter(
        center: Offset(box.maxWidth / 2, box.maxHeight / 2),
        width: width,
        height: height,
      );
      return Stack(
        children: [
          CustomPaint(
            size: Size(box.maxWidth, box.maxHeight),
            painter: _OverlayPainter(rect),
          ),
          Positioned.fromRect(
            rect: rect,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: _scannerAccent, width: 2),
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _OverlayPainter extends CustomPainter {
  const _OverlayPainter(this.hole);
  final Rect hole;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: .58);
    final path = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(14)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter oldDelegate) =>
      oldDelegate.hole != hole;
}
