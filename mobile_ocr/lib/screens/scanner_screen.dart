import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/utils/nim_parser.dart';
import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import '../services/api_service.dart';
import 'attendance_list_screen.dart';
import 'manual_nim_screen.dart';

const _iosAccent = Color(0xFF007AFF);
const _iosSeparator = Color(0xFFC6C6C8);
const _iosDestructive = Color(0xFFFF3B30);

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
  Color _messageColor = const Color(0xFF3C3C43);

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    try {
      final records = await _attendance.getRecords(widget.session.localId);
      if (mounted) setState(() => _count = records.length);
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Jumlah hadir belum dapat dimuat.';
          _messageColor = const Color(0xFFFF9500);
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
          _messageColor = const Color(0xFFFF9500);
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
          _messageColor = const Color(0xFFFF9500);
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('NIM $nim sudah tercatat.')));
      } else {
        setState(() {
          _count++;
          _message = 'Kehadiran dicatat · NIM $nim';
          _messageColor = _iosAccent;
        });
        if (!scannerStopped) await _scanner.stop();
        shouldResumeScanner = true;
        if (!mounted) return;
        await showCupertinoDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => CupertinoAlertDialog(
            title: const Column(
              children: [
                Icon(
                  CupertinoIcons.checkmark_circle_fill,
                  color: _iosAccent,
                  size: 40,
                ),
                SizedBox(height: 8),
                Text('NIM Berhasil Dicatat'),
              ],
            ),
            content: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'NIM $nim tercatat pada presensi ${widget.session.namaKelas}.',
              ),
            ),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Lanjut Scan'),
              ),
            ],
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _message = error.message;
          _messageColor = Colors.redAccent;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Kehadiran tidak dapat dicatat. Coba lagi.';
          _messageColor = _iosDestructive;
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
        CupertinoPageRoute(builder: (_) => const ManualNimScreen()),
      );
      if (nim != null && mounted) {
        await _recordNim(
          nim,
          busyAlready: true,
          scannerStopped: true,
          source: 'manual',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Input NIM tidak dapat dibuka. Coba lagi.';
          _messageColor = _iosDestructive;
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
      CupertinoPageRoute(
        builder: (_) => AttendanceListScreen(session: widget.session),
      ),
    );
    if (mounted && widget.session.isActive) await _scanner.start();
    await _loadCount();
  }

  Future<void> _endSession() async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Akhiri Presensi?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Sesi “${widget.session.namaKelas}” akan ditutup. Pemindaian baru tidak dapat ditambahkan setelah ini.',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Lanjut Scan'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Akhiri Sesi'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _attendance.endSession(widget.session.localId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sesi tidak dapat diakhiri. Coba lagi.'),
          ),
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
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _scanner, onDetect: _onDetect),
          const _BarcodeOverlay(),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CupertinoButton(
                          padding: const EdgeInsets.all(8),
                          minimumSize: const Size(38, 38),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Icon(
                            CupertinoIcons.chevron_back,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            widget.session.namaKelas,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        ValueListenableBuilder<MobileScannerState>(
                          valueListenable: _scanner,
                          builder: (context, state, _) => CupertinoButton(
                            padding: const EdgeInsets.all(8),
                            minimumSize: const Size(38, 38),
                            onPressed: () async {
                              await _scanner.toggleTorch();
                              setState(() => _torchOn = !_torchOn);
                            },
                            child: Icon(
                              _torchOn
                                  ? CupertinoIcons.bolt_fill
                                  : CupertinoIcons.bolt_slash,
                              color: _torchOn
                                  ? const Color(0xFFFFD60A)
                                  : Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            '$_count hadir',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    10,
                    16,
                    bottomPadding > 0 ? bottomPadding + 8 : 18,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7).withValues(alpha: 0.9),
                    border: Border(
                      top: BorderSide(
                        color: _iosSeparator.withValues(alpha: 0.7),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: _iosSeparator,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _message ?? 'Arahkan barcode KTM ke dalam bingkai',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _message == null
                              ? const Color(0xFF3C3C43)
                              : _messageColor,
                          fontSize: 14,
                          fontWeight: _message == null
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                onPressed: _busy ? null : _manualInput,
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      CupertinoIcons.keyboard,
                                      size: 18,
                                      color: _iosAccent,
                                    ),
                                    SizedBox(width: 7),
                                    Text(
                                      'Input NIM',
                                      style: TextStyle(
                                        color: _iosAccent,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                color: _iosAccent,
                                borderRadius: BorderRadius.circular(12),
                                onPressed: _openAttendanceList,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      CupertinoIcons.person_2,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      'Daftar ($_count)',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        onPressed: _endSession,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.stop_circle,
                              size: 17,
                              color: _iosDestructive,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Akhiri Presensi',
                              style: TextStyle(
                                color: _iosDestructive,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarcodeOverlay extends StatelessWidget {
  const _BarcodeOverlay();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth * 0.84;
      final height = box.maxHeight * 0.22;
      final centerY = box.maxHeight * 0.42;
      final rect = Rect.fromCenter(
        center: Offset(box.maxWidth / 2, centerY),
        width: width,
        height: height,
      );
      return CustomPaint(
        size: Size(box.maxWidth, box.maxHeight),
        painter: _ViewfinderPainter(rect),
      );
    },
  );
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter(this.hole);
  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    const cornerRadius = 16.0;
    const bracketLength = 24.0;

    final scrimPaint = Paint()..color = Colors.black.withValues(alpha: 0.48);
    final scrimPath = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(hole, const Radius.circular(cornerRadius)),
      )
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(scrimPath, scrimPaint);

    final hairlinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;
    canvas.drawRRect(
      RRect.fromRectAndRadius(hole, const Radius.circular(cornerRadius)),
      hairlinePaint,
    );

    final bracketPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final l = hole.left;
    final t = hole.top;
    final r = hole.right;
    final b = hole.bottom;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(l, t + bracketLength)
        ..lineTo(l, t + cornerRadius)
        ..arcToPoint(
          Offset(l + cornerRadius, t),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(l + bracketLength, t),
      bracketPaint,
    );

    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(r - bracketLength, t)
        ..lineTo(r - cornerRadius, t)
        ..arcToPoint(
          Offset(r, t + cornerRadius),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(r, t + bracketLength),
      bracketPaint,
    );

    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(r, b - bracketLength)
        ..lineTo(r, b - cornerRadius)
        ..arcToPoint(
          Offset(r - cornerRadius, b),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(r - bracketLength, b),
      bracketPaint,
    );

    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(l + bracketLength, b)
        ..lineTo(l + cornerRadius, b)
        ..arcToPoint(
          Offset(l, b - cornerRadius),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(l, b - bracketLength),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter oldDelegate) =>
      oldDelegate.hole != hole;
}
