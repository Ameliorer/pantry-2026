# Séance 5 · corrigé

Ce document commente les décisions. L'énoncé est dans `TP.md` de `session-05-start`.

## Du `Cubit` au `Bloc`

L'étape intermédiaire de l'exercice 1 n'est pas conservée dans le code, elle figure ici. La logique
de la séance 4 passe telle quelle dans un `Cubit<SearchState>` :

```dart
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository) : super(const SearchEmpty());

  final ProductRepository _repository;
  CancelToken? _inFlight;

  // _run choisit la lecture par code-barres ou la recherche par termes,
  // exactement comme _byBarcode et _byTerms de la séance 4.
  Future<void> search(String terms, {int page = 1}) async {
    _inFlight?.cancel('nouvelle recherche');
    final token = CancelToken();
    _inFlight = token;
    emit(const SearchLoading());
    try {
      final state = await _run(terms.trim(), page, token);
      if (token == _inFlight) emit(state);          // la comparaison de la séance 4
    } on ApiFailure catch (failure) {
      if (token == _inFlight) emit(SearchError(failure: failure));
    } on DioException catch (error) {
      if (!CancelToken.isCancel(error)) rethrow;
    }
  }

  @override
  Future<void> close() {
    _inFlight?.cancel('recherche fermée');
    return super.close();
  }
}
```

Le diff du `Cubit` au `Bloc` tient en trois changements :

| `Cubit` | `Bloc` |
|---|---|
| des méthodes, `search` et `goToPage` | des événements, `SearchTermsChanged` et `SearchPageRequested` |
| la comparaison `token == _inFlight` avant chaque `emit` | un transformer, `restartable` |
| la recherche à la validation | la recherche à la frappe, filtrée par le debounce |

Le `Bloc` apporte ici ce qu'un `Cubit` ne sait pas faire : décider **quand** traiter un
événement. Sans ce besoin, le `Cubit` suffit, comme pour le stock et les favoris.

## Transformers

Un transformer est une fonction de flux. La composition s'écrit donc comme un appel :

```dart
static EventTransformer<E> _debounceRestartable<E>(Duration duration) {
  return (events, mapper) =>
      restartable<E>()(debounced(events, duration), mapper);
}
```

Sept frappes pour « nutella » produisent sept événements, **une** requête et deux changements d'état, chargement puis
résultats.

Le debounce réduit le nombre de recherches ; il ne règle pas la course. Avec une recherche
« nutella » retardée de 2 s puis une recherche « pain » immédiate, la réponse de « nutella »
arrive après celle de « pain » : sans `restartable`, elle l'écraserait. Avec, l'écran garde « pain ».

**`restartable` ignore la réponse, il n'arrête pas la requête.** Le premier gestionnaire, interrompu par le second, va **jusqu'au bout** de son attente ; seul son
`emit` est ignoré. `restartable` reprend la forme du `flatMapLatest` de Kotlin : il annule
l'abonnement au gestionnaire et marque son `Emitter` comme terminé, sans rien savoir de ce que le
gestionnaire attendait. `flatMapLatest` annule en plus la coroutine précédente, et l'appel
`suspend` avec elle ; rien n'arrête un `Future`. Le `CancelToken` reste donc indispensable, et il est annulé à deux endroits : au début de chaque
recherche, et dans `close()`.

Le jeton est **partagé** par les deux gestionnaires. `restartable` ne règle la course qu'entre
événements du même type : une saisie pendant le chargement d'une page lancerait deux gestionnaires
indépendants. Le jeton commun arrête la requête de l'autre.

## Bloc créé par l'écran

`SearchBloc` est créé par `SearchPage`, et non à la racine. Son état ne sert qu'à cet écran.
`BlocProvider` le ferme quand l'écran disparaît, et `close()` annule la requête en cours.

À l'inverse, `StockCubit` et `FavoritesCubit` sont à la racine, parce que plusieurs écrans les
lisent.

## Stock

`StockCubit` reprend les règles de la portée de la séance 3, sans en changer une : remplacement par
code-barres, nouvelle liste à chaque opération.

Son état est écrit avec `freezed`, parce que deux champs y changent indépendamment. Filtrer ne
touche pas à la liste, ajouter ne touche pas au filtre : `copyWith` ne nomme que ce qui change. La
liste filtrée n'est pas stockée, elle se calcule à la demande dans `visibleProducts`.

`FavoritesCubit`, lui, n'a qu'un champ : un `Cubit<Set<String>>` suffit, et `freezed`
n'apporterait rien.

## Granularité

Avec trois produits en stock, marquer un favori reconstruit le compteur
et l'étoile touchée. **Aucune ligne, aucune liste**, et les deux autres étoiles restent intactes.

Deux `BlocSelector` font ce travail :

- le compteur réduit l'ensemble des favoris à sa taille, un `int` ;
- chaque étoile le réduit à « ce produit est-il un favori ? », un `bool`.

Un sélecteur ne reconstruit que si la valeur **sélectionnée** change. L'étoile d'un autre produit
reçoit la même réponse qu'avant, et ne bouge pas.

**Un `Set` se compare par identité.** `toggle` construit un nouvel ensemble à chaque appel. Modifier
l'ensemble courant puis l'émettre laisserait l'état « égal » au précédent, et rien ne serait
reconstruit.

## Observateur

`AppBlocObserver` trace `onEvent` et `onChange`. Un `Cubit` n'a pas d'événement : `StockCubit` et
`FavoritesCubit` n'apparaissent que par `onChange`. Comparer les deux montre le travail du
transformer : pour « nutella », sept lignes `SearchBloc ← SearchTermsChanged`, deux lignes de
changement.

Les noms affichés viennent de `runtimeType`. Un build de release les raccourcit : après un
`flutter build web`, la console n'affiche que `minified:om ← minified:oo`. La trace se lit sous
`flutter run`, en debug, et un observateur qui doit servir en production écrit ses propres noms au
lieu de s'en remettre à `runtimeType`.

## Listener

Bonus de l'exercice 2 : un produit retiré du stock quitte les favoris. Un `BlocListener` à la
racine réagit à une diminution du stock et appelle `retainOnly`. Ni `StockCubit` ni
`FavoritesCubit` ne connaît l'autre, et le listener ne construit rien : un effet de bord n'a rien à
faire dans un `builder`.

`listenWhen` ne déclenche le listener que lorsque le stock diminue. Sans lui, chaque filtre saisi
dans la recherche du stock appellerait `retainOnly` pour rien.

## `RepositoryProvider` et ses limites

`RepositoryProvider` remplace la portée écrite en séance 4. Il a la même limite : la dépendance ne
se lit que depuis l'arbre de widgets. Un intercepteur `dio`, qui n'a pas de `BuildContext`, ne
peut pas y lire un magasin de jetons. C'est le problème que la séance 6 traite.

## Points à relever au débrief

1. **Que montre le diff du `Cubit` au `Bloc` ?** La comparaison `token == _inFlight` disparaît,
   remplacée par `restartable`. Le `CancelToken` reste : `restartable` n'arrête pas la requête.
2. **Le `CancelToken` a-t-il été gardé ?** Sans lui, l'écran reste juste, mais le journal du
   `LogInterceptor` montre chaque recherche remplacée aller jusqu'à son `*** Response ***`.
3. **Où le bloc est-il créé ?** À la racine, il survit à l'écran : la recherche précédente
   réapparaît au retour, et une requête en cours continue après la sortie.
4. **Que reconstruit un favori marqué ?** Avec un `BlocSelector` par endroit, le compteur et
   l'étoile touchée. Avec un `BlocBuilder<FavoritesCubit, …>` autour de la page, chaque ligne
   visible, ce que la console montre en lignes `Rebuilding ProductListTile`.
5. **Que produit `context.watch` dans un callback ?** Une assertion à l'exécution : « Tried to
   listen to a value exposed with provider, from outside of the widget tree ».
6. **Qu'est-ce que `RepositoryProvider` ne sait pas fournir ?** Une dépendance à ce qui n'est pas
   un widget, comme un intercepteur `dio`. La séance 6 sort les dépendances de l'arbre.
