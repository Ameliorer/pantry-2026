import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pantry/blocs/search_state.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository) : super(const SearchEmpty());

  final ProductRepository _repository;

  String _terms = '';

  /// Jeton de la requête en cours.
  ///
  /// Rien n'annule un `Future` : sans ce jeton, une recherche lancée puis
  /// remplacée continue jusqu'au bout, et sa réponse peut écraser celle de la
  /// requête suivante si elle arrive après. L'annulation est explicite.
  CancelToken? _inFlight;

  static final _barcodePattern = RegExp(r'^\d+$');

  @override
  Future<void> close() {
    // La requête en cours n'a plus de destinataire : la laisser vivre
    // consommerait du réseau pour un écran détruit.
    _inFlight?.cancel('écran quitté');
    return super.close();
  }

  Future<void> search(String terms) async {
    _terms = terms.trim();
    await _search();
  }

  Future<void> changePage(int page) async {
    await _search(page: page);
  }

  Future<void> _search({int page = 1}) async {
    final terms = _terms;

    // L'annulation précède tout retour anticipé : une saisie vidée pendant
    // une requête ne doit pas voir revenir la réponse de cette requête.
    // Remettre `_inFlight` à `null` écarte aussi une réponse déjà arrivée,
    // que l'annulation ne peut plus arrêter.
    _inFlight?.cancel('nouvelle recherche');
    _inFlight = null;
    if (terms.isEmpty) {
      emit(const SearchEmpty());
      return;
    }

    final cancelToken = CancelToken();
    _inFlight = cancelToken;

    final repository = _repository;
    emit(const SearchLoading());

    try {
      final state = _barcodePattern.hasMatch(terms)
          ? await _byBarcode(repository, terms, cancelToken)
          : await _byTerms(repository, terms, page, cancelToken);

      // Le cubit peut avoir été fermé pendant l'attente, et une requête
      // remplacée ne doit pas écraser l'état de celle qui lui a succédé.
      if (isClosed || cancelToken != _inFlight) {
        return;
      }
      emit(state);
    } on ApiFailure catch (failure) {
      if (isClosed || cancelToken != _inFlight) {
        return;
      }
      emit(SearchError(failure: failure));
    } on DioException catch (error) {
      // Seule l'annulation remonte sous cette forme : elle est délibérée et
      // n'a pas à produire d'écran d'erreur.
      if (!CancelToken.isCancel(error)) {
        rethrow;
      }
    }
  }

  Future<SearchState> _byBarcode(
    ProductRepository repository,
    String barcode,
    CancelToken token,
  ) async {
    final product = await repository.fetchByBarcode(
      barcode,
      cancelToken: token,
    );
    if (product == null) {
      return SearchEmpty(terms: barcode);
    }
    return SearchData(
      page: ProductPage(products: [product], count: 1, page: 1, pageSize: 1),
    );
  }

  Future<SearchState> _byTerms(
    ProductRepository repository,
    String terms,
    int page,
    CancelToken token,
  ) async {
    final results = await repository.search(
      terms,
      page: page,
      cancelToken: token,
    );
    if (results.products.isEmpty) {
      return SearchEmpty(terms: terms);
    }
    return SearchData(page: results);
  }
}
