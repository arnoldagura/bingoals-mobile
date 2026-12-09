import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/api/api_client.dart';
import 'data/cache/local_cache.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();
  final cache = await LocalCache.open(container.read(secureStorageProvider));
  container.dispose();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(
    ProviderScope(
      overrides: [localCacheProvider.overrideWithValue(cache)],
      child: const BingoalsApp(),
    ),
  );
}
