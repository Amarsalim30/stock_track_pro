import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class BarcodeScannerScreen extends StatefulWidget {
  final Function(String barcode)? onScanned;
  const BarcodeScannerScreen({super.key, this.onScanned});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  bool _scanned = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Barcode')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_scanned) return;
          final barcodes = capture.barcodes;
          final String code = barcodes.first.rawValue ?? '';
          if (code.isNotEmpty) {
            _scanned = true;
            widget.onScanned?.call(code);
            Navigator.pop(context, code);
          }
        },
      ),
    );
  }
}
