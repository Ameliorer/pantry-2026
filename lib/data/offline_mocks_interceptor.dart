import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;

/// Exige un jeton sur la lecture produit et la recherche, hors ligne.
///
/// Le service du cours l'exige à partir de la séance 6, par un réglage côté
/// serveur. Ce drapeau en est l'équivalent pour les mocks :
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_REQUIRE_AUTH=true
/// ```
const bool offlineRequiresAuth = bool.fromEnvironment('PANTRY_REQUIRE_AUTH');

/// Durée de vie d'un jeton d'accès hors ligne, en secondes.
///
/// Cinq minutes par défaut, comme le service. La raccourcir rend l'expiration
/// observable sans attendre :
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_REQUIRE_AUTH=true \
///   --dart-define=PANTRY_ACCESS_TTL=20
/// ```
const int offlineAccessTtl = int.fromEnvironment(
  'PANTRY_ACCESS_TTL',
  defaultValue: 300,
);

/// Répond aux requêtes depuis `assets/mocks/` au lieu du réseau.
///
/// **Ce fichier n'est pas l'objet du TP.** Il remplace le transport, et rien
/// d'autre : les chemins, les paramètres et les enveloppes sont ceux du
/// service du cours, lui-même calqué sur Open Food Facts. Le code écrit contre
/// cet intercepteur fonctionne sans modification contre le vrai service, et
/// réciproquement.
///
/// Les dix-huit fiches servies sont des réponses du service du cours, réduites
/// aux champs qu'il expose. Elles en conservent les défauts : marque vide, nom
/// français vide, Nutri-Score `not-applicable`, contenance en texte libre.
///
/// Trois réponses de la lecture produit sont reproduites, celles de l'API :
///
///  - produit présent, `3017620422003` : `200`, avec `status: 1` ;
///  - code accepté mais absent, `3770123456783` : **`404`**, sans clé
///    `product` ;
///  - code refusé, `123` : **`200`**, avec `status: 0`. Un client qui ne
///    regarde que le statut HTTP croit à un succès.
///
/// Les paramètres de panne `_fault` et `_delay_ms` sont honorés comme par le
/// service. Ils sont posés sur les requêtes par `FaultInjectionInterceptor`.
///
/// L'authentification est imitée elle aussi, à une différence près : **tout
/// mot de passe non vide est accepté**. Le mot de passe de la promotion n'est
/// écrit nulle part dans ce dépôt. Un échec de connexion se provoque par
/// `PANTRY_FAULT=401`.
class OfflineMocksInterceptor extends Interceptor {
  /// Fiches chargées une fois, puis conservées.
  Map<String, Map<String, dynamic>>? _products;

  static const _indexAsset = 'assets/mocks/index.json';

  /// Durée de vie d'un jeton d'accès : celle du service, sauf
  /// `PANTRY_ACCESS_TTL`.
  static const _accessTokenLifetime = Duration(seconds: offlineAccessTtl);
  static const _defaultPageSize = 20;
  static const _maxPageSize = 50;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final fault = options.queryParameters['_fault']?.toString();
    final delay = int.tryParse(
      options.queryParameters['_delay_ms']?.toString() ?? '',
    );

    if (delay != null && delay > 0) {
      await Future<void>.delayed(Duration(milliseconds: delay.clamp(0, 30000)));
    }

    // Le service vérifie le jeton **avant** d'appliquer une panne : sans
    // jeton valide, `_fault=500` répond `401`, pas `500`.
    if (offlineRequiresAuth && _isProtected(options.path)) {
      final refusal = _checkToken(options);
      if (refusal != null) {
        return _deliver(handler, options, refusal);
      }
    }

    // Le service garde la connexion ouverte sans répondre : seul un délai du
    // client y met fin. Sans délai, l'écran attend indéfiniment, ce qui est
    // exactement ce que la panne doit montrer.
    //
    // Le transport réel est imité. Dans le navigateur, aucun en-tête
    // n'arrive : le délai de connexion part, ou à défaut celui de réception,
    // et l'erreur est un `connectionTimeout`. Ailleurs, la connexion est
    // établie, et c'est le délai de réception qui part.
    if (fault == 'timeout') {
      final connect = options.connectTimeout ?? Duration.zero;
      final receive = options.receiveTimeout ?? Duration.zero;
      final limit = kIsWeb && connect > Duration.zero ? connect : receive;
      if (limit <= Duration.zero) {
        return;
      }
      await Future<void>.delayed(limit);
      return handler.reject(
        kIsWeb
            ? DioException.connectionTimeout(
                timeout: limit,
                requestOptions: options,
              )
            : DioException.receiveTimeout(
                timeout: limit,
                requestOptions: options,
              ),
        true,
      );
    }

    if (fault != null) {
      final rejection = _fault(options, fault);
      if (rejection != null) {
        return handler.reject(rejection, true);
      }
      final response = _faultResponse(options, fault);
      if (response != null) {
        return _deliver(handler, options, response);
      }
    }

    final path = options.path;
    if (path == '/auth/login' && options.method == 'POST') {
      return _deliver(handler, options, _login(options));
    }
    if (path.startsWith('/api/v2/product/')) {
      return _deliver(handler, options, await _product(options));
    }
    if (path.startsWith('/api/v2/search')) {
      return _deliver(handler, options, await _search(options));
    }

    _deliver(
      handler,
      options,
      Response<dynamic>(requestOptions: options, statusCode: 404),
    );
  }

  /// Rend une réponse comme le ferait le transport réel.
  ///
  /// Le statut passe par le `validateStatus` du client : un statut refusé
  /// devient une `DioException`, exactement comme une réponse du réseau.
  ///
  /// Le second argument, `true`, laisse passer la réponse ou l'erreur par les
  /// intercepteurs suivants. Sans lui, `dio` les sauterait, et un intercepteur
  /// d'authentification ne verrait jamais un `401` venu des mocks.
  void _deliver(
    RequestInterceptorHandler handler,
    RequestOptions options,
    Response<dynamic> response,
  ) {
    final status = response.statusCode ?? 0;
    if (options.validateStatus(status)) {
      handler.resolve(response, true);
    } else {
      handler.reject(
        DioException.badResponse(
          statusCode: status,
          requestOptions: options,
          response: response,
        ),
        true,
      );
    }
  }

  /// Endpoints qui exigent un jeton, comme sur le service.
  bool _isProtected(String path) =>
      path.startsWith('/api/v2/product/') || path.startsWith('/api/v2/search');

  /// Refus d'une requête dont le jeton manque, a expiré ou est illisible.
  ///
  /// Comme le service, l'en-tête doit commencer par `Bearer ` exactement,
  /// majuscule comprise.
  Response<dynamic>? _checkToken(RequestOptions options) {
    final header = options.headers['Authorization']?.toString() ?? '';
    final expiry = header.startsWith('Bearer ')
        ? _expiryOf(header.substring('Bearer '.length))
        : null;
    if (expiry != null && DateTime.now().isBefore(expiry)) {
      return null;
    }
    return _json(
      options,
      401,
      {'status': 0, 'status_verbose': 'invalid or expired token'},
      headers: {'www-authenticate': 'Bearer'},
    );
  }

  /// Échéance portée par un jeton émis par [_login], ou `null`.
  DateTime? _expiryOf(String token) {
    // `offline.<identifiant>.<échéance>`, l'identifiant pouvant lui-même
    // contenir des points : seuls le premier et le dernier segment comptent.
    final parts = token.split('.');
    if (parts.length < 3 || parts.first != 'offline') {
      return null;
    }
    final millis = int.tryParse(parts.last);
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  /// `POST /auth/login`, avec la réponse du service.
  ///
  /// Le jeton n'est pas signé : il ne protège rien hors ligne, il sert à
  /// reproduire la forme de la réponse et l'expiration au bout de cinq
  /// minutes.
  Response<dynamic> _login(RequestOptions options) {
    final body = options.data;
    final username = body is Map ? body['username']?.toString() ?? '' : '';
    final password = body is Map ? body['password']?.toString() ?? '' : '';
    if (password.isEmpty) {
      return _json(options, 401, {
        'status': 0,
        'status_verbose': 'invalid credentials',
      });
    }

    final now = DateTime.now();
    String token(Duration lifetime) =>
        'offline.$username.${now.add(lifetime).millisecondsSinceEpoch}';

    return _json(options, 200, {
      'access_token': token(_accessTokenLifetime),
      'token_type': 'Bearer',
      'expires_in': _accessTokenLifetime.inSeconds,
      'refresh_token': token(const Duration(hours: 8)),
    });
  }

  /// Pannes qui se traduisent par une exception côté client.
  DioException? _fault(RequestOptions options, String fault) {
    switch (fault) {
      case 'offline':
        return DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'simulated connection error',
        );
      default:
        return null;
    }
  }

  /// Pannes qui se traduisent par une réponse HTTP.
  Response<dynamic>? _faultResponse(RequestOptions options, String fault) {
    switch (fault) {
      case '500':
        return _json(options, 500, {
          'status': 0,
          'status_verbose': 'internal error',
        });
      case '503':
        return _json(
          options,
          503,
          {'status': 0, 'status_verbose': 'service unavailable'},
          headers: {'retry-after': '30'},
        );
      case '429':
        return _json(
          options,
          429,
          {'status': 0, 'status_verbose': 'rate limited'},
          headers: {'retry-after': '5'},
        );
      case '401':
        return _json(
          options,
          401,
          {'status': 0, 'status_verbose': 'invalid or expired token'},
          headers: {'www-authenticate': 'Bearer'},
        );
      case 'empty':
        // `dio` décode un corps vide en `null`, et non en chaîne vide :
        // l'intercepteur rend la même valeur que le transformer par défaut.
        return Response<dynamic>(
          requestOptions: options,
          statusCode: 200,
        );
      case 'malformed':
        return Response<dynamic>(
          requestOptions: options,
          statusCode: 200,
          data: '{"status": 1, "product": {"code": "30176204',
        );
      default:
        return null;
    }
  }

  Future<Response<dynamic>> _product(RequestOptions options) async {
    final products = await _loaded();
    // Dernier segment du chemin, sans le « .json » que l'API impose.
    final file = options.path.split('/').last;
    final barcode = file.endsWith('.json')
        ? file.substring(0, file.length - '.json'.length)
        : file;

    // Règle de l'API : `123` et `0000000000000` sont refusés et renvoyés sous
    // la forme `00000123` et `00000000`, tandis que `3017620422004`, dont la
    // clé de contrôle est fausse, est accepté et répond `404`. Le service
    // retire les zéros de tête, refuse ce qui compte moins de huit chiffres,
    // et complète le code refusé à huit chiffres.
    final digits = RegExp(r'^\d+$').hasMatch(barcode)
        ? barcode.replaceFirst(RegExp('^0+'), '')
        : null;
    if (digits == null || digits.length < 8) {
      return _json(options, 200, {
        // Une saisie non numérique est renvoyée telle quelle. L'application
        // n'en envoie pas à cet endpoint.
        'code': digits == null ? barcode : digits.padLeft(8, '0'),
        'status': 0,
        'status_verbose': 'no code or invalid code',
      });
    }

    final product = products[barcode];
    if (product == null) {
      return _json(options, 404, {
        'code': barcode,
        'status': 0,
        'status_verbose': 'product not found',
      });
    }

    return _json(options, 200, {
      'code': barcode,
      'product': product,
      'status': 1,
      'status_verbose': 'product found',
    });
  }

  Future<Response<dynamic>> _search(RequestOptions options) async {
    final products = await _loaded();
    final query = options.queryParameters;
    final terms = (query['search_terms']?.toString() ?? '')
        .trim()
        .toLowerCase();
    final page = int.tryParse(query['page']?.toString() ?? '') ?? 1;
    final pageSize =
        (int.tryParse(query['page_size']?.toString() ?? '') ?? _defaultPageSize)
            .clamp(1, _maxPageSize);

    // Le service indexe le texte par FTS5, qui ignore les accents. Hors ligne,
    // une comparaison en minuscules suffit au jeu de dix-huit fiches.
    final matches = products.values.where((product) {
      if (terms.isEmpty) {
        return true;
      }
      final name =
          '${product['product_name_fr'] ?? ''} '
                  '${product['product_name'] ?? ''} '
                  '${product['brands'] ?? ''}'
              .toLowerCase();
      return name.contains(terms);
    }).toList();

    final skip = (page - 1) * pageSize;
    final window = skip >= matches.length
        ? const <Map<String, dynamic>>[]
        : matches.sublist(skip, (skip + pageSize).clamp(0, matches.length));

    return _json(options, 200, {
      'count': matches.length,
      'page': page,
      'page_count': window.length,
      'page_size': pageSize,
      'products': window,
      'skip': skip,
    });
  }

  Future<Map<String, Map<String, dynamic>>> _loaded() async {
    final cached = _products;
    if (cached != null) {
      return cached;
    }

    final index = jsonDecode(
      await rootBundle.loadString(_indexAsset),
    ) as Map<String, dynamic>;
    final barcodes = (index['barcodes'] as List<dynamic>).cast<String>();

    final products = <String, Map<String, dynamic>>{};
    for (final barcode in barcodes) {
      final raw = await rootBundle.loadString(
        'assets/mocks/product_$barcode.json',
      );
      final envelope = jsonDecode(raw) as Map<String, dynamic>;
      products[barcode] = envelope['product'] as Map<String, dynamic>;
    }

    return _products = products;
  }

  Response<dynamic> _json(
    RequestOptions options,
    int statusCode,
    Map<String, dynamic> body, {
    Map<String, String> headers = const {},
  }) {
    return Response<dynamic>(
      requestOptions: options,
      statusCode: statusCode,
      data: body,
      headers: Headers.fromMap({
        'content-type': ['application/json'],
        for (final entry in headers.entries) entry.key: [entry.value],
      }),
    );
  }
}
