import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pantry/blocs/favorites_state.dart';

/// Les favoris, et les opérations qui les modifient
class FavoritesCubit extends Cubit<FavoritesState> {
  FavoritesCubit() : super(const FavoritesState());

  /// Ajoute un produit aux favoris, ou le retire s'il y est déjà
  void toggle(String barcode) {
    final barcodes = state.barcodes;

    emit(
      state.copyWith(
        barcodes: state.isFavorite(barcode)
            ? {
                for (final code in barcodes)
                  if (code != barcode) code,
              }
            : {...barcodes, barcode},
      ),
    );
  }
}
