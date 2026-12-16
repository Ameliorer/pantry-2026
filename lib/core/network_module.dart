import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import 'package:pantry/core/api_client.dart';
import 'package:pantry/data/auth_interceptor.dart';

/// Dépendances qui ne viennent pas de ce projet.
///
/// `Dio` est une classe de paquet : impossible d'y poser `@lazySingleton`. Un
/// module déclare comment la construire.
@module
abstract class NetworkModule {
  @lazySingleton
  Dio dio(AuthInterceptor authInterceptor) => createDio(authInterceptor);
}
