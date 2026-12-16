import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/auth_repository.dart';
import 'package:pantry/data/token_store.dart';

sealed class AuthState {
  const AuthState();
}

class SignedOut extends AuthState {
  const SignedOut({this.errorText});

  final String? errorText;
}

class SigningIn extends AuthState {
  const SigningIn();
}

class SignedIn extends AuthState {
  const SignedIn(this.username);

  final String username;
}

@injectable
class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repository, this._token) : super(const SignedOut());

  final AuthRepository _repository;
  final TokenStore _token;
  
  Future<void> signIn(String username, String password) async {
    if (state is SigningIn) return; // si on est déjà en train de se connecter, on ne fait rien

    emit(const SigningIn());  // on passe à l'état "en cours de connexion"

    // on essaye de se connecter avec le repository, et on gère les erreurs s'il y en a 
    try {
      final token = await _repository.login(
        username: username,
        password: password,
      );


      _token.save(token); // on sauvegarde les jetons dans le TokenStore
      emit(SignedIn(username)); // on passe à l'état "connecté"

      // s'il  a une erreur, on la gére et on passe à l'état déconnecté avec le bon message d'erreur
    } on ApiFailure catch (failure) {
      // gestion du message d'erreur 
      final message = switch (failure) {
        Unauthorized() => 'Identifiant ou mot de passe refusé.',
        NetworkUnreachable() => 'Impossible de joindre le service.',
        RequestTimeout() => 'Le service met trop de temps à répondre.',
        RateLimited() => 'Trop de tentatives. Réessaie dans un instant.',
        ServerFailure(:final statusCode) => 'Erreur du service (HTTP $statusCode).',
        MalformedResponse() => 'La réponse du service est illisible.',
      };

      emit(SignedOut(errorText: message));  // on emet l'état déconnecté avec le message d'erreur
    }
  }

  void signOut() {
    _token.clear();   // on nettoye le token
    emit(const SignedOut());  // on passe à l'état déconnecté
  }
}
