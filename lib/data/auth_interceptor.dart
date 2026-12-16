import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:pantry/data/token_store.dart';

@lazySingleton
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._token);
  final TokenStore _token;
  
   @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _token.accessToken;

    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }
}
