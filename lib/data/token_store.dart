import 'package:injectable/injectable.dart';
import 'package:pantry/data/auth_repository.dart';


@lazySingleton
class TokenStore {
  AuthTokens? _tokens;

  String? get accessToken => _tokens?.accessToken;

  void save(AuthTokens tokens) => _tokens = tokens;

  void clear() => _tokens = null;
}
