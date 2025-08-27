// lib/data/providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';

final apiProvider = Provider<Api>((_) => Api());

final walletsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiProvider);
  return api.listWallets();
});