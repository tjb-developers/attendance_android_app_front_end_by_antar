import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'portal_widgets.dart';

const _documents = MethodChannel('attendance/portal_documents');

Future<Uint8List> _attachment(String filename) async {
  final data = await rootBundle.load('assets/demo_documents/$filename');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

Future<void> downloadPortalDocument(
  BuildContext context,
  String filename, {
  Future<Uint8List> Function()? load,
}) async {
  try {
    final bytes = await (load?.call() ?? _attachment(filename));
    final saved = await _documents.invokeMethod<bool>('save', {
      'name': filename,
      'bytes': bytes,
    });
    if (context.mounted && saved == true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Saved $filename')));
    }
  } catch (e) {
    debugPrint('[PortalDocument] Download failed: $e');
    if (context.mounted) {
      final msg = e.toString().contains('HandshakeException')
          ? 'Cannot reach document server over this network (TLS error). Try mobile data or ask admin.'
          : 'Could not save the PDF. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }
}

Future<void> viewPortalDocument(
  BuildContext context,
  String filename, {
  Future<Uint8List> Function()? load,
}) {
  late final document = load?.call() ?? _attachment(filename);
  Future<Map<Object?, Object?>> preview(int index) async {
    final bytes = await document;
    final result = await _documents.invokeMapMethod<Object?, Object?>(
      'preview',
      {'bytes': bytes, 'page': index},
    );
    if (result == null) throw StateError('Empty preview');
    return result;
  }

  var page = 0;
  late var image = preview(page);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => StatefulBuilder(
      builder: (context, refresh) => FractionallySizedBox(
        heightFactor: .78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(filename, style: portalType(14, weight: FontWeight.w700)),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<Map<Object?, Object?>>(
                  future: image,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text(
                          'Preview unavailable. Save the PDF to open it in your reader.',
                        ),
                      );
                    }
                    if (!snapshot.hasData ||
                        snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final data = snapshot.data!;
                    final pages = data['pages'] as int;
                    void turn(int index) => refresh(() {
                      page = index;
                      image = preview(page);
                    });
                    return Column(
                      children: [
                        Expanded(
                          child: InteractiveViewer(
                            key: ValueKey(page),
                            child: Image.memory(
                              data['image'] as Uint8List,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        if (pages > 1)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Previous page',
                                onPressed: page > 0
                                    ? () => turn(page - 1)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Text('${page + 1} / $pages'),
                              IconButton(
                                tooltip: 'Next page',
                                onPressed: page + 1 < pages
                                    ? () => turn(page + 1)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              PortalAction(
                'Download',
                icon: Icons.download_outlined,
                color: Colors.white,
                fill: portalTeal,
                onTap: () => downloadPortalDocument(
                  sheet,
                  filename,
                  load: () => document,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Generates a valid single-page PDF 1.4 document containing [lines].
Uint8List buildTextPdf(List<String> lines) {
  String esc(String s) => s
      .replaceAll('\\', '\\\\')
      .replaceAll('(', '\\(')
      .replaceAll(')', '\\)')
      .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ');

  final wrapped = <String>[];
  for (final line in lines) {
    if (line.length <= 82) {
      wrapped.add(line);
      continue;
    }
    var rem = line;
    while (rem.length > 82) {
      var cut = rem.lastIndexOf(' ', 82);
      if (cut <= 0) cut = 82;
      wrapped.add(rem.substring(0, cut).trimRight());
      rem = rem.substring(cut).trimLeft();
    }
    if (rem.isNotEmpty) wrapped.add(rem);
  }

  final buf = StringBuffer('BT\n/F1 11 Tf\n54 756 Td\n16 TL\n');
  for (var i = 0; i < wrapped.length && i < 42; i++) {
    buf.writeln('(${esc(wrapped[i])}) Tj T*');
  }
  buf.write('ET');
  final stream = buf.toString();

  final objs = <String>[
    '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n',
    '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n',
    '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n',
    '4 0 obj << /Length ${stream.length} >>\nstream\n$stream\nendstream\nendobj\n',
    '5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n',
  ];

  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final obj in objs) {
    offsets.add(out.length);
    out.write(obj);
  }
  final xrefPos = out.length;
  out.writeln('xref');
  out.writeln('0 ${objs.length + 1}');
  out.writeln('0000000000 65535 f ');
  for (var i = 1; i < offsets.length; i++) {
    out.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
  }
  out.writeln('trailer << /Size ${objs.length + 1} /Root 1 0 R >>');
  out.writeln('startxref');
  out.writeln('$xrefPos');
  out.write('%%EOF');
  return Uint8List.fromList(latin1.encode(out.toString()));
}
