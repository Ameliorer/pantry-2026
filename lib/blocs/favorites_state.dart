import 'package:freezed_annotation/freezed_annotation.dart';

part 'favorites_state.freezed.dart';

/// Les codes-barres des produits favoris.
@freezed
abstract class FavoritesState with _$FavoritesState {
  const factory FavoritesState({
    @Default(<String>{}) Set<String> barcodes,
  }) = _FavoritesState;

  const FavoritesState._();

  /// Indique si le produit fait partie des favoris.
  bool isFavorite(String barcode) {
    return barcodes.contains(barcode);
  }

  /// Nombre de produits favoris.
  int get count => barcodes.length;
}
