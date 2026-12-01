import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/feedback.dart';
import '../../authentication/domain/app_user.dart';
import '../../shopping_lists/domain/models.dart';
import '../../shopping_lists/domain/quick_parser.dart';
import '../../shopping_lists/presentation/list_providers.dart';
import '../data/catalog_repository.dart';

/// Full-screen camera that returns the first barcode it reads, or null.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.qrCode,
    ],
  );
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish(String? code) {
    if (_done) return;
    _done = true;
    context.pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(s.scanBarcode),
        actions: [
          IconButton(tooltip: s.flashlight, icon: const Icon(Icons.flashlight_on_outlined), onPressed: _controller.toggleTorch),
        ],
      ),
      body: Stack(fit: StackFit.expand, children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final value = capture.barcodes.firstOrNull?.rawValue;
            if (value != null && value.trim().isNotEmpty) _finish(value.trim());
          },
        ),
        // Aiming frame.
        IgnorePointer(
          child: Center(
            child: Container(
              width: 280,
              height: 160,
              decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 32,
          child: Column(children: [
            Text(s.scanHint, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)),
              onPressed: () => _finish(null),
              child: Text(s.typeInstead),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Scan → look the code up in the shared catalog → add to [list].
/// Unknown codes ask for a name once, then the catalog remembers it.
Future<void> scanAndAdd(BuildContext context, WidgetRef ref, ShoppingList list, AppUser user) async {
  final s = ref.read(stringsProvider);
  final code = await context.push<String>('/scan');
  if (code == null || !context.mounted) return;

  final catalog = ref.read(catalogRepositoryProvider);
  final known = await catalog.lookup(code, uid: user.uid);
  if (!context.mounted) return;

  ProductDraft draft;
  if (known != null && known.name.isNotEmpty) {
    draft = ProductDraft(name: known.name, categoryId: known.categoryId, unit: known.unit, barcode: code);
  } else {
    final name = await askText(context,
        title: s.newBarcodeTitle, label: s.productName, hint: s.newBarcodeHint(code), confirmLabel: s.save, cancelLabel: s.cancel);
    if (name == null || !context.mounted) return;
    final parsed = QuickParser.parse(name);
    draft = ProductDraft(
      name: parsed.name,
      quantity: parsed.quantity,
      unit: parsed.unit,
      categoryId: parsed.categoryId,
      barcode: code,
    );
    // Fire and forget: the shared catalog is a convenience.
    catalog.save(code, name: draft.name, categoryId: draft.categoryId, unit: draft.unit, uid: user.uid);
  }
  fireAndReport(context, ref.read(listRepositoryProvider).addProduct(list, draft, user), s.somethingWrong);
  showMessage(context, s.addedTo(list.name));
}
