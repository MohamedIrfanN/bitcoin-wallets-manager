// lib/data/api.dart
import 'package:dio/dio.dart';

class Api {
  final Dio _dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));

  Future<List<Map<String, dynamic>>> listWallets() async {
    final res = await _dio.get('/api/wallets');
    return (res.data as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createWallet({required String name, String? mnemonic}) async {
    final res = await _dio.post('/api/create_wallet', data: {
      'name': name,
      'mnemonic': mnemonic,
    });
    return res.data as Map<String, dynamic>;
  }

  Future<bool> deleteWallet(String name) async {
    final res = await _dio.delete('/api/wallets/$name');
    return (res.data as Map<String, dynamic>)['ok'] == true;
  }

  Future<List<Map<String, dynamic>>> listTx(String name, {int limit = 5}) async {
    final res = await _dio.get('/api/wallets/$name/transactions', queryParameters: {'limit': limit});
    return (res.data as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> listUtxos(String name, {int limit = 25}) async {
    final res = await _dio.get('/api/wallets/$name/utxos', queryParameters: {'limit': limit});
    return (res.data as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getWalletBalance(String name) async {
    final res = await _dio.get('/api/wallets/$name/balance');
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> getReceiveAddress(String name, {bool fresh = false}) async {
    final res = await _dio.get(
      '/api/wallets/$name/receive',
      queryParameters: {'fresh': fresh},
    );
    return Map<String, dynamic>.from(res.data ?? {});
  }


  Future<Map<String, dynamic>> createTransaction({
    required String wallet,
    required String toAddress,
    required int amountSats,
    String? message,
  }) async {
    // Adjust the path if your backend uses a different route
    final res = await _dio.post('/api/tx/create', data: {
      'wallet_name': wallet,
      'to_address': toAddress,
      'amount': amountSats,
      if (message != null && message.isNotEmpty) 'message': message,
    });
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> broadcastTx({required String rawtx}) async {
    // Adjust the path if your backend uses a different route
    final res = await _dio.post('/api/tx/broadcast', data: {'rawtx': rawtx});
    return (res.data as Map).cast<String, dynamic>();
  }


  Future<Map<String, dynamic>> createAndBroadcast({
    required String wallet,
    required String toAddress,
    required int amountSats,
    String? message,
  }) async {
    final res = await _dio.post('/api/tx/create_and_broadcast', data: {
      'wallet_name': wallet,
      'to_address': toAddress,
      'amount': amountSats,
      if (message != null && message.isNotEmpty) 'message': message,
    });
    return (res.data as Map).cast<String, dynamic>();
  }


  Future<bool> validateRecipient(String address) async {
    final res = await _dio.get(
      '/api/validate_address',
      queryParameters: {'address': address},
    );
    return (res.data?['valid'] == true);
  }


  Future<List<Map<String, dynamic>>> getReceiveHistory(String name, {int limit = 20}) async {
    final res = await _dio.get(
      '/api/wallets/$name/receive/history',
      queryParameters: {'limit': limit},
    );
    // final data = res.data ?? {};
    final list = res.data as List;
    print(list);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList(growable: false);
  }


  Future<Map<String, dynamic>> getWalletInfo(String name) async {
    final res = await _dio.get('/api/wallets/$name/info');
    return Map<String, dynamic>.from(res.data ?? {});
  }
}