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
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList(growable: false);
  }


  Future<Map<String, dynamic>> getWalletInfo(String name) async {
    final res = await _dio.get('/api/wallets/$name/info');
    return Map<String, dynamic>.from(res.data ?? {});
  }



///////////////////////////////////////

  Future<Map<String, dynamic>> createMultisigWallet({
    required String name,
    required int mRequired,
    required List<String> cosignerXpubs,
    String? myMnemonic, // optional, only if backend needs it to derive your xpub
  }) async {
    print(name);
    print(mRequired);
    print(cosignerXpubs);
    print(myMnemonic);
    final res = await _dio.post(
      '/api/ms/wallets',
      data: {
        'name': name,
        'm_required': mRequired,
        'cosigner_xpubs': cosignerXpubs,
        if (myMnemonic != null) 'my_mnemonic': myMnemonic,
      },
    );
    return Map<String, dynamic>.from(res.data ?? {});
  }


  Future<Map<String, dynamic>> createAndSignPsbt({
    required String wallet,
    required String toAddress,
    required int amountSats,
  }) async {
    final res = await _dio.post(
      '/api/ms/wallets/$wallet/psbt',
      data: {
        'to': toAddress,
        'amount_sats': amountSats,
      },
    );
    return (res.data as Map).cast<String, dynamic>();
  }



  Future<Map<String, dynamic>> createAndSaveTx({
    required String wallet,
    required String toAddress,
    required int amountSats,
  }) async {
    final res = await _dio.post(
      '/api/ms/tx/create-save',
      data: {
        "wallet_name": wallet,
        "to_address": toAddress,
        "amount": amountSats,
        "message": "",
      },
    );
    return (res.data as Map).cast<String, dynamic>();
  }


  Future<Map<String, dynamic>> getMsWalletInfo(String name) async {
    final res = await _dio.get('/api/ms/wallets/$name/info');
    final data = res.data ?? {};
    return Map<String, dynamic>.from(data);
  }



  Future<Map<String, dynamic>> msSignTx({
    required String path,
    required String mnemonic,
  }) async {
    final res = await _dio.post(
      '/api/ms/tx/sign',
      data:{
        'path': path,
        'mnemonic': mnemonic,
      },
    );
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> msBroadcastTx({required String path}) async {
    final res = await _dio.post(
      '/api/ms/tx/broadcast',
      data: {'path': path},
    );
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> msCheckTx({
    required String path,
  }) async {
    final res = await _dio.post(
      '/api/ms/tx/check',
      data: {
        'path': path,
      },
    );
    return (res.data as Map).cast<String, dynamic>();
  }
}