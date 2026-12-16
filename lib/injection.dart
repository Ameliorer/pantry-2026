import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import 'package:pantry/injection.config.dart';

/// Le conteneur de l'application.
///
/// Il n'est lu qu'à deux endroits, les points d'entrée : `main.dart`, qui
/// crée les cubits partagés, et `router.dart`, qui crée le bloc de chaque
/// écran. En dessous, chaque classe reçoit ses dépendances par son
/// constructeur, et ignore l'existence du conteneur.
final GetIt getIt = GetIt.instance;

/// Enregistre toutes les dépendances, une fois, avant `runApp`.
///
/// La liste n'est plus écrite à la main : `build_runner` la génère dans
/// `injection.config.dart`, à partir des annotations posées sur chaque classe.
/// Une classe ajoutée ou un constructeur modifié impose de relancer
/// `dart run build_runner build`.
@InjectableInit()
void configureDependencies() => getIt.init();
