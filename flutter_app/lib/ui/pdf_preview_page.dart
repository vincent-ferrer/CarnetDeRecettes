import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import 'app_scope.dart';
import 'theme.dart';

/// Affiche un PDF et le présente à l'utilisateur (aperçu, impression, partage, enregistrement).
abstract class PdfPresenter {
  Future<void> show(BuildContext context, {required Uint8List bytes, required String fileName});
}

class PreviewPdfPresenter implements PdfPresenter {
  const PreviewPdfPresenter();

  @override
  Future<void> show(BuildContext context, {required Uint8List bytes, required String fileName}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => PdfPreviewPage(bytes: bytes, fileName: fileName)),
    );
  }
}

class PdfPreviewPage extends StatelessWidget {
  const PdfPreviewPage({super.key, required this.bytes, required this.fileName});

  final Uint8List bytes;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final files = AppScope.filesOf(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(fileName, style: serifStyle(context, 16), overflow: TextOverflow.ellipsis),
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: PdfPreview(
        build: (format) async => bytes,
        pdfFileName: fileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        actions: [
          IconButton(
            tooltip: 'Enregistrer le PDF',
            icon: const Icon(Icons.save_alt),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final saved = await files.saveBytes(fileName, bytes);
              if (saved) messenger.showSnackBar(const SnackBar(content: Text('PDF enregistré')));
            },
          ),
        ],
      ),
    );
  }
}
