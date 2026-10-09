import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Trace dans la console les événements reçus et les changements d'état.
///
/// Un `BlocObserver` voit passer **tous** les blocs et cubits de
/// l'application : c'est un point d'observation unique, branché une fois dans
/// `main`, sans toucher au code des blocs.
///
/// `onEvent` montre ce qui entre, `onChange` ce qui en sort. Comparer les deux
/// rend visible le travail d'un transformer : sept événements de frappe,
/// une seule recherche.
///
/// Les noms viennent de `runtimeType`, que la compilation en release
/// raccourcit : un `flutter build web` n'affiche que `minified:om`. La trace
/// se lit en debug, sous `flutter run`.
class AppBlocObserver extends BlocObserver {
  const AppBlocObserver();

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    debugPrint('${bloc.runtimeType} ← ${_label(event)}');
  }

  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    debugPrint(
      '${bloc.runtimeType} : '
      '${_label(change.currentState)} → ${_label(change.nextState)}',
    );
  }

  /// Nom lisible d'un état ou d'un événement.
  ///
  /// Le type suffit, à deux retouches près : le soulignement des classes
  /// générées par `freezed`, et la taille des collections.
  static String _label(Object? value) {
    final type = '${value.runtimeType}'.replaceFirst(RegExp('^_'), '');
    return value is Iterable ? '$type (${value.length})' : type;
  }
}
