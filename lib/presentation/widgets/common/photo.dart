import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_constants.dart';

/// A photo from the server, decoded no larger than it is shown.
class NetworkPhoto extends StatelessWidget {
  final String url;

  const NetworkPhoto(this.url, {super.key});

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
    return LayoutBuilder(
      builder: (context, constraints) => CachedNetworkImage(
        imageUrl: url.startsWith('http') ? url : '${ApiConstants.baseUrl}$url',
        fit: BoxFit.cover,
        width: constraints.maxWidth,
        height: constraints.maxHeight,
        memCacheWidth: constraints.hasBoundedWidth
            ? (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .ceil()
            : null,
        placeholder: (_, _) => placeholder,
        errorWidget: (_, _, _) => Stack(
          fit: StackFit.expand,
          children: [placeholder, const Icon(Icons.broken_image_outlined)],
        ),
      ),
    );
  }
}

/// Lets the user take or choose a photo. Null if they change their mind.
Future<XFile?> pickPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(sheet, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from library'),
            onTap: () => Navigator.pop(sheet, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  return ImagePicker().pickImage(
    source: source,
    maxWidth: 1200,
    maxHeight: 1200,
    imageQuality: 85,
  );
}
