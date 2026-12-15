import 'package:flutter/services.dart';

/// Abstraction for picking a local profile image from the device gallery.
abstract class DadPhotoPicker {
  Future<String?> pickImageFromGallery();
}

/// Uses the native Android gallery picker MethodChannel with safe fallback.
class AndroidGalleryPhotoPicker implements DadPhotoPicker {
  const AndroidGalleryPhotoPicker();

  static const MethodChannel _channel =
      MethodChannel('momcareai/gallery_picker');

  @override
  Future<String?> pickImageFromGallery() async {
    try {
      return await _channel.invokeMethod<String>('pickImage');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
