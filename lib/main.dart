import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'parsers/card_parser.dart';
import 'parsers/passbook_parser.dart';

void main() {
  runApp(const CardPassbookScannerApp());
}

class CardPassbookScannerApp extends StatelessWidget {
  const CardPassbookScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OCR Scanner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B87)),
        scaffoldBackgroundColor: const Color(0xFFF7F9FB),
        useMaterial3: true,
      ),
      home: const ScannerHomePage(),
    );
  }
}

enum ScanMode { card, passbook }

class ScannerHomePage extends StatefulWidget {
  const ScannerHomePage({super.key});

  @override
  State<ScannerHomePage> createState() => _ScannerHomePageState();
}

class _ScannerHomePageState extends State<ScannerHomePage> {
  final ImagePicker _imagePicker = ImagePicker();

  ScanMode _mode = ScanMode.card;
  File? _imageFile;
  CardDetails? _cardDetails;
  BankDetails? _bankDetails;
  String _statusMessage = 'Scan a card or passbook to extract details.';
  String _lastRawText = '';
  bool _isProcessing = false;

  Future<void> _pickAndScan(ImageSource source) async {
    XFile? pickedFile;

    try {
      pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 1800,
      );
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = _permissionMessage(source, error.code);
        _isProcessing = false;
      });
      return;
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = source == ImageSource.camera
            ? 'Camera could not be opened. Please check permission and try again.'
            : 'Gallery could not be opened. Please check permission and try again.';
        _isProcessing = false;
      });
      return;
    }

    if (pickedFile == null) {
      return;
    }

    if (!mounted) {
      return;
    }

    final selectedFile = pickedFile;

    setState(() {
      _isProcessing = true;
      _imageFile = File(selectedFile.path);
      _statusMessage = 'Reading text from image...';
      _cardDetails = null;
      _bankDetails = null;
    });

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(selectedFile.path);
      final recognizedText = await recognizer.processImage(inputImage);
      final rawText = recognizedText.text.trim();

      if (rawText.isEmpty) {
        if (!mounted) {
          return;
        }
        setState(() {
          _statusMessage =
              'No readable text found. Try a sharper image with better light.';
        });
        return;
      }

      final isDuplicate = rawText == _lastRawText;
      _lastRawText = rawText;

      if (!mounted) {
        return;
      }

      setState(() {
        if (_mode == ScanMode.card) {
          _cardDetails = parseCard(rawText);
          _statusMessage = _cardDetails!.hasData
              ? isDuplicate
                    ? 'Duplicate scan detected. Showing the previous data again.'
                    : 'Card details extracted.'
              : 'No valid card data found. Try another angle or a clearer scan.';
        } else {
          _bankDetails = parsePassbook(rawText);
          _statusMessage = _bankDetails!.hasData
              ? isDuplicate
                    ? 'Duplicate scan detected. Showing the previous data again.'
                    : 'Bank details extracted.'
              : 'No bank details found. Try a clearer passbook image.';
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Scan failed. Please try again with another image.';
      });
    } finally {
      await recognizer.close();
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  String _permissionMessage(ImageSource source, String errorCode) {
    final isCamera = source == ImageSource.camera;
    final permissionDenied =
        errorCode.contains('denied') ||
        errorCode.contains('restricted') ||
        errorCode.contains('permission');

    if (permissionDenied) {
      return isCamera
          ? 'Camera permission was denied. Enable camera access in app settings.'
          : 'Photo permission was denied. Enable photo access in app settings.';
    }

    return isCamera
        ? 'Camera is unavailable. Please try again or choose Gallery.'
        : 'Gallery is unavailable. Please try again or use Camera.';
  }

  void _changeMode(ScanMode mode) {
    if (_mode == mode) {
      return;
    }

    setState(() {
      _mode = mode;
      _cardDetails = null;
      _bankDetails = null;
      _statusMessage = mode == ScanMode.card
          ? 'Scan a credit or debit card.'
          : 'Scan or upload a passbook image.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('OCR Data Scanner'),
        backgroundColor: colorScheme.surface,
        surfaceTintColor: colorScheme.surface,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<ScanMode>(
              segments: const [
                ButtonSegment(
                  value: ScanMode.card,
                  icon: Icon(Icons.credit_card),
                  label: Text('Card'),
                ),
                ButtonSegment(
                  value: ScanMode.passbook,
                  icon: Icon(Icons.account_balance),
                  label: Text('Passbook'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (value) => _changeMode(value.first),
            ),
            const SizedBox(height: 16),
            _ActionPanel(
              isProcessing: _isProcessing,
              onCamera: () => _pickAndScan(ImageSource.camera),
              onGallery: () => _pickAndScan(ImageSource.gallery),
            ),
            const SizedBox(height: 16),
            _PreviewPanel(imageFile: _imageFile),
            const SizedBox(height: 16),
            _StatusPanel(message: _statusMessage, isProcessing: _isProcessing),
            const SizedBox(height: 16),
            if (_mode == ScanMode.card)
              _CardResult(details: _cardDetails)
            else
              _BankResult(details: _bankDetails),
          ],
        ),
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.isProcessing,
    required this.onCamera,
    required this.onGallery,
  });

  final bool isProcessing;
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: isProcessing ? null : onCamera,
            icon: const Icon(Icons.photo_camera),
            label: const Text('Camera'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isProcessing ? null : onGallery,
            icon: const Icon(Icons.photo_library),
            label: const Text('Gallery'),
          ),
        ),
      ],
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({required this.imageFile});

  final File? imageFile;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE0E6ED)),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageFile == null
          ? const Center(
              child: Icon(
                Icons.image_search,
                size: 56,
                color: Color(0xFF8A98A8),
              ),
            )
          : Image.file(imageFile!, fit: BoxFit.cover, width: double.infinity),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.message, required this.isProcessing});

  final String message;
  final bool isProcessing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE0E6ED)),
      ),
      child: Row(
        children: [
          if (isProcessing)
            const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(Icons.info_outline, color: Color(0xFF176B87)),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _CardResult extends StatelessWidget {
  const _CardResult({required this.details});

  final CardDetails? details;

  @override
  Widget build(BuildContext context) {
    return _ResultPanel(
      title: 'Card Details',
      rows: [
        _ResultRow('Card Number', details?.maskedNumber ?? 'Not found'),
        _ResultRow('Expiry Date', details?.expiryDate ?? 'Not found'),
        _ResultRow('Card Holder', details?.cardHolderName ?? 'Not found'),
      ],
    );
  }
}

class _BankResult extends StatelessWidget {
  const _BankResult({required this.details});

  final BankDetails? details;

  @override
  Widget build(BuildContext context) {
    return _ResultPanel(
      title: 'Bank Details',
      rows: [
        _ResultRow('Account Holder', details?.accountHolderName ?? 'Not found'),
        _ResultRow('Account Number', details?.accountNumber ?? 'Not found'),
        _ResultRow('IFSC Code', details?.ifscCode ?? 'Not found'),
      ],
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.title, required this.rows});

  final String title;
  final List<_ResultRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE0E6ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          for (final row in rows) ...[
            Text(row.label, style: const TextStyle(color: Color(0xFF65758B))),
            const SizedBox(height: 4),
            SelectableText(
              row.value,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            if (row != rows.last) const Divider(height: 22),
          ],
        ],
      ),
    );
  }
}

class _ResultRow {
  const _ResultRow(this.label, this.value);

  final String label;
  final String value;
}
