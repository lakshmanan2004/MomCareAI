import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/network/authenticated_api_client.dart';
import '../../core/data/family_context_store.dart';
import 'auth_controller.dart';
import 'pregnancy_setup_step3_screen.dart';

Future<void> savePrivatePhoto(Uint8List input) async {
  final account = AuthController.instance.currentUser;
  if (account == null) throw StateError('Sign in first');
  final codec = await ui.instantiateImageCodec(
    input,
    targetWidth: 256,
    allowUpscaling: false,
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final edge = image.width < image.height ? image.width : image.height;
      final source = Rect.fromLTWH(
        (image.width - edge) / 2,
        (image.height - edge) / 2,
        edge.toDouble(),
        edge.toDouble(),
      );
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(
        image,
        source,
        const Rect.fromLTWH(0, 0, 256, 256),
        Paint(),
      );
      final picture = recorder.endRecording();
      final thumbnail = await picture.toImage(256, 256);
      picture.dispose();
      final bytes = await thumbnail.toByteData(format: ui.ImageByteFormat.png);
      thumbnail.dispose();
      if (account != AuthController.instance.currentUser || bytes == null) {
        throw StateError('Photo unavailable');
      }
      await AuthenticatedApiClient().postMultipart(
        path: '/users/profile/photo',
        fieldName: 'file',
        fileName: 'avatar.png',
        contentType: 'image/png',
        bytes: bytes.buffer.asUint8List(),
      );
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

class PrivateProfilePhoto extends StatefulWidget {
  const PrivateProfilePhoto({
    super.key,
    required this.hasPhoto,
    required this.fallback,
  });
  final bool hasPhoto;
  final Widget fallback;
  @override
  State<PrivateProfilePhoto> createState() => _PrivateProfilePhotoState();
}

class _PrivateProfilePhotoState extends State<PrivateProfilePhoto> {
  final account = AuthController.instance.currentUser;
  MemoryImage? image;
  bool busy = false;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    if (widget.hasPhoto) _load();
  }

  void _forget() {
    revision++;
    image?.evict();
    image = null;
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  Future<void> _load() async {
    final current = ++revision;
    try {
      final bytes = await AuthenticatedApiClient().getBytes(
        '/users/profile/photo',
      );
      if (!mounted ||
          current != revision ||
          account != AuthController.instance.currentUser) {
        return;
      }
      setState(() {
        _forget();
        image = MemoryImage(bytes);
      });
    } catch (_) {
      if (mounted && current == revision) setState(_forget);
    }
  }

  Future<void> _edit() async {
    if (busy ||
        account == null ||
        AuthController.instance.currentUser != account) {
      return;
    }
    final tamil = Localizations.localeOf(context).languageCode == 'ta';
    final remove = await showDialog<bool>(
      context: context,
      builder: (ctx) => SimpleDialog(
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tamil ? 'படத்தைத் தேர்வு செய்' : 'Choose photo'),
          ),
          if (widget.hasPhoto || image != null)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tamil ? 'படத்தை நீக்கு' : 'Remove photo'),
            ),
        ],
      ),
    );
    if (!mounted ||
        remove == null ||
        account != AuthController.instance.currentUser) {
      return;
    }
    setState(() => busy = true);
    try {
      if (remove) {
        final yes = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              tamil ? 'படத்தை நீக்கவா?' : 'Remove your profile photo?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tamil ? 'ரத்து' : 'Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tamil ? 'நீக்கு' : 'Remove'),
              ),
            ],
          ),
        );
        if (yes != true ||
            !mounted ||
            account != AuthController.instance.currentUser) {
          return;
        }
        await AuthenticatedApiClient().deleteJson('/users/profile/photo');
        if (mounted) setState(_forget);
      } else {
        final picked = await DeviceProfilePhotoPicker().pickFromGallery();
        if (!mounted ||
            picked == null ||
            account != AuthController.instance.currentUser) {
          return;
        }
        await savePrivatePhoto(picked.bytes);
        if (mounted && account == AuthController.instance.currentUser) {
          await _load();
        }
      }
      if (mounted && account == AuthController.instance.currentUser) {
        await FamilyContextStore.shared.loadAll(forceRefresh: true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tamil
                  ? 'மீண்டும் முயற்சிக்கவும்.'
                  : 'Couldn’t update the photo. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Profile photo',
    child: GestureDetector(
      onTap: _edit,
      behavior: HitTestBehavior.opaque,
      child: ClipOval(
        child: busy
            ? const Center(child: CircularProgressIndicator())
            : image == null || account != AuthController.instance.currentUser
            ? widget.fallback
            : Image(
                image: image!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => widget.fallback,
              ),
      ),
    ),
  );
}
