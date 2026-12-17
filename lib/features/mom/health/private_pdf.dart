import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

Future<(int, Uint8List)> renderPrivatePage(Uint8List bytes, int page) async {
  final result = await const MethodChannel(
    'momcareai/pdf',
  ).invokeMapMethod<String, dynamic>('render', {'bytes': bytes, 'page': page});
  return (result!['count'] as int, result['image'] as Uint8List);
}

class PrivatePdf extends StatefulWidget {
  const PrivatePdf(this.bytes, {super.key});
  final Uint8List bytes;
  @override
  State<PrivatePdf> createState() => _PrivatePdfState();
}

class _PrivatePdfState extends State<PrivatePdf> {
  int page = 0, count = 0;
  MemoryImage? image;
  bool busy = true;
  @override
  void initState() {
    super.initState();
    _load(0);
  }

  void _clear() {
    final old = image;
    image = null;
    if (old != null) {
      old.evict();
      old.bytes.fillRange(0, old.bytes.length, 0);
    }
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  Future<void> _load(int number) async {
    setState(() {
      _clear();
      busy = true;
      page = number;
    });
    try {
      final (total, data) = await renderPrivatePage(widget.bytes, number);
      if (!mounted) {
        data.fillRange(0, data.length, 0);
        return;
      }
      count = total;
      image = MemoryImage(data);
    } catch (_) {
      // Protected, damaged or unsupported documents cannot be previewed.
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tamil = Localizations.localeOf(context).languageCode == 'ta';
    if (busy) {
      return const SizedBox.square(
        dimension: 48,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (image == null) {
      return Text(
        tamil
            ? 'இந்த ஆவணத்தை இங்கு திறக்க முடியவில்லை.'
            : 'This document can’t be previewed here.',
      );
    }
    return SizedBox(
      width: MediaQuery.sizeOf(context).width * .8,
      height: MediaQuery.sizeOf(context).height * .48,
      child: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              key: ValueKey(page),
              maxScale: 5,
              child: Image(image: image!, fit: BoxFit.contain),
            ),
          ),
          if (count > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context)
                      .previousPageTooltip,
                  onPressed: page > 0 ? () => _load(page - 1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${page + 1} / $count'),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                  onPressed: page + 1 < count ? () => _load(page + 1) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
