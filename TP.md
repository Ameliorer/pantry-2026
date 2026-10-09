# Séance 6 · TP : injection de dépendances

Deux exercices, un par créneau de TP. À l'issue de la séance, les dépendances de l'application sont
déclarées une fois, construites par un conteneur, et l'application présente un jeton d'accès sur
chaque requête.

| | Exercice | Créneau |
|---|---|---|
| 1 | Câblage : `get_it` écrit à la main, puis `injectable` | TP 1, 60 min |
| 2 | Authentification : un graphe de dépendances réel | TP 2, 60 min |

**À partir de la pause, le service du cours exige un jeton.** Une recherche sans jeton reçoit
`401`, et l'écran affiche « Connexion requise, ou session expirée. ». L'exercice 2 rétablit
l'accès : ses étapes 1 à 5 sont la priorité en séance. L'étape 6 peut se terminer en dehors.

L'exercice 2 se fait aussi bien avec la version écrite à la main de l'exercice 1 qu'avec la version
`injectable`.

## Démarrer

```bash
git switch session-06-start
flutter pub get
dart run build_runner build
flutter run -d chrome
```

Travailler sur une branche personnelle, au nom de la personne ou des membres du groupe
(`tp06-alice-bob` pour un TP fait à deux) :

```bash
git switch -c tp06-<noms>
```

Le travail est poussé en fin de séance sur le fork du groupe, déclaré comme remote `perso` à la
séance 5. Un groupe sans fork le prépare dès le début du TP :

1. Sur `github.com/mduruisseau/pantry-2026`, bouton *Fork*, depuis le compte GitHub d'un membre
   du groupe.
2. Sur le poste qui poussera, déclarer ce fork comme remote `perso`, où `<login>` est le compte
   qui porte le fork :

```bash
git remote add perso https://github.com/<login>/pantry-2026.git
```

`origin` reste le dépôt du cours : les branches des séances suivantes y sont publiées.

## Point de départ

La branche part du corrigé de la séance 5. Les dépendances y sont encore construites à la main :
`RepositoryProvider` dans `main.dart` crée le repository, `SearchPage` crée son bloc.

Fourni, et hors sujet du TP :

| Fichier | Rôle |
|---|---|
| `lib/data/auth_repository.dart` | `AuthRepository.login`, qui échange un identifiant et un mot de passe contre des jetons, sans les conserver |
| `lib/ui/widgets/login_form.dart` | `LoginForm`, le formulaire de connexion : il valide la saisie et appelle `onSubmit` |
| `lib/data/offline_mocks_interceptor.dart` | imite désormais la connexion et le `401` du service |

### Contrat d'intégration

Ces éléments sont imposés, pour que le débrief compare les mêmes choses.

| Élément | Forme |
|---|---|
| le conteneur | `lib/injection.dart`, qui expose `getIt` et `configureDependencies()` |
| les points d'entrée | `main.dart` et `router.dart`, **seuls** fichiers autorisés à lire `getIt` |
| la session | `AuthCubit`, avec `signIn(String username, String password)` et `signOut()` |
| l'écran de connexion | `LoginPage`, sur la route `/login` |

## Connexion hors ligne

Le service n'exige un jeton qu'à partir de la pause. Hors ligne, les mocks ont le même réglage, à
activer au même moment :

```bash
flutter run -d chrome --dart-define=PANTRY_OFFLINE=true --dart-define=PANTRY_REQUIRE_AUTH=true
```

Hors ligne, **tout mot de passe non vide est accepté**. Un refus de connexion se provoque par
`--dart-define=PANTRY_FAULT=401`. L'expiration du jeton se provoque sans attendre cinq minutes,
par `--dart-define=PANTRY_ACCESS_TTL=20` : le jeton d'accès vit alors vingt secondes.

Le mot de passe du service est donné en séance, et se demande à l'enseignant en cas d'absence.
Les branches des séances 2 à 5 ne présentent aucun jeton : à partir de la pause, elles se
relancent hors ligne, avec `--dart-define=PANTRY_OFFLINE=true`.

---

## Exercice 1 · `get_it` à la main, puis `injectable`

### Paquets à ajouter

```bash
flutter pub add get_it:9.2.1                                          # étape 1
flutter pub add injectable:3.0.0 dev:injectable_generator:3.1.3      # étape 3
```

`injectable_generator` écrit `lib/injection.config.dart` : il passe par `build_runner`, comme `freezed`.

### Travail attendu

1. **`get_it` écrit à la main.** `lib/injection.dart` déclare `getIt` et `configureDependencies()`,
   qui enregistre :

   | Dépendance | Rôle |
   |---|---|
   | `Dio` | le client HTTP, construit par `createDio()` |
   | `ProductRepository` | l'accès aux fiches |
   | `SearchBloc` | la recherche |
   | `StockCubit`, `FavoritesCubit` | le stock et les favoris, partagés par les écrans |

   `main` appelle `configureDependencies()` avant `runApp`. `RepositoryProvider` disparaît.
   `SearchPage` ne construit plus son bloc : la route `/search` le lui fournit, depuis le
   conteneur.
2. **Un commit**, pour garder le point de comparaison :
   `git add -A && git commit -m "get_it manuel"`. La branche `session-06-getit-manuel`, publiée
   pendant le TP, porte cet état, pour repartir de là en cas de blocage.
3. **`injectable`.** La liste écrite à la main est remplacée par des annotations sur chaque
   classe, puis générée par `build_runner` dans `lib/injection.config.dart`.
4. **Comparer** `injection.config.dart` à la liste écrite à l'étape 1. Enfin, un second commit,
   `git add -A && git commit -m "injectable"`, puis `git diff HEAD~1 HEAD` : la liste quitte
   `injection.dart`, les annotations arrivent sur les classes.

### Critères d'acceptation

- [ ] `grep -rnE "getIt|GetIt" lib/ui lib/blocs lib/data` ne renvoie rien
- [ ] `RepositoryProvider` n'apparaît plus nulle part
- [ ] La recherche fonctionne comme en séance 5 : « nutella » donne des résultats, deux hors ligne
- [ ] Quitter la recherche, puis la rouvrir : le champ et les résultats sont vierges
- [ ] Le stock et les favoris sont conservés en passant d'un écran à l'autre
- [ ] Chaque dépendance enregistrée à l'étape 1 figure dans `injection.config.dart`
- [ ] `flutter analyze` ne signale rien

### Points d'attention

**Un hot reload ne relance pas `main`.** Une dépendance ajoutée à `configureDependencies()` n'est
enregistrée qu'au prochain hot restart. D'ici là, l'application lève :

```
Bad state: GetIt: Object/factory with type SearchBloc is not registered inside GetIt.
(Did you accidentally do GetIt sl=GetIt.instance(); instead of GetIt sl=GetIt.instance;
Did you forget to register it?)
```

Un hot restart vide aussi le stock et les favoris : rien n'est persisté avant la séance 7.

**Le conteneur construit, `BlocProvider` ferme.** Un bloc rendu par le conteneur est fermé par le
`BlocProvider` qui le demande, quand l'écran disparaît. Le choix entre `registerFactory`,
`registerLazySingleton` et `registerSingleton` décide de ce qu'obtient l'écran suivant.

**Une classe de paquet ne porte pas d'annotation.** `Dio` n'est pas écrit dans ce projet : un
`@module` déclare comment le construire.

**Le fichier généré n'est pas versionné.** Comme les fichiers `freezed`, `injection.config.dart`
se régénère par `dart run build_runner build`, après chaque classe ajoutée ou constructeur
modifié.

---

## Exercice 2 · authentification

Contre le service, après la pause ; hors ligne, avec `PANTRY_OFFLINE=true` et
`PANTRY_REQUIRE_AUTH=true`.

### Travail attendu

1. **Un `TokenStore`**, dans `lib/data/token_store.dart`, qui garde en mémoire les jetons de la
   session ouverte.
2. **Un `AuthInterceptor`**, dans `lib/data/auth_interceptor.dart`, qui pose
   `Authorization: Bearer <jeton d'accès>` sur chaque requête quand une session est ouverte.
3. **`Dio` construit avec cet intercepteur**, par le conteneur.
4. **Un `AuthCubit`**, dans `lib/blocs/auth_cubit.dart` : `signIn` obtient les jetons par
   `AuthRepository` et les range dans le `TokenStore`, `signOut` les efface. La forme de l'état
   est libre.
5. **Une `LoginPage`** sur la route `/login`, qui affiche `LoginForm`, le désactive pendant la
   connexion, affiche la raison d'un refus, et quitte l'écran une fois connecté. Tant que
   l'étape 6 n'est pas faite, l'écran s'ouvre en saisissant `/#/login` dans la barre d'adresse.
6. **Le compte dans la barre de `StockPage`** : l'identifiant quand une session est ouverte, et
   la déconnexion en un geste ; sinon, un accès à `/login`.

### Critères d'acceptation

- [ ] Avant toute connexion, « nutella » affiche « Connexion requise, ou session expirée. »
- [ ] Après connexion, la même recherche donne des résultats
- [ ] La barre affiche l'identifiant saisi (étape 6)
- [ ] Après déconnexion, la recherche est de nouveau refusée (étape 6)
- [ ] Avec `PANTRY_FAULT=401`, la connexion échoue et l'écran de connexion le dit
- [ ] Cinq minutes après la connexion, vingt secondes hors ligne avec `PANTRY_ACCESS_TTL=20`, la
      recherche est refusée : le jeton a expiré, et rien ne le renouvelle encore
- [ ] L'intercepteur reçoit le `TokenStore` par son constructeur, sans lire `getIt`
- [ ] `flutter analyze` ne signale rien

### Points d'attention

**L'ordre des intercepteurs.** Les intercepteurs voient la requête dans leur ordre
d'enregistrement. Hors ligne, les mocks vérifient le jeton comme le service : un intercepteur
d'authentification placé **après** eux arrive trop tard, et toutes les requêtes reçoivent `401`.
Contre le service, le même code fonctionne, ce qui rend l'erreur difficile à voir.

**Une seule instance du magasin.** L'écran de connexion écrit dans le `TokenStore`, l'intercepteur
y lit. Deux instances, et la connexion réussit pendant que chaque requête part sans jeton.

**Le schéma s'écrit `Bearer`.** Le service du cours refuse `bearer`, et un jeton présenté sans
le mot `Bearer`, alors que la norme HTTP ne distingue pas la casse du schéma. Écrit `Bearer`, il
est accepté partout.

**Le `401` de la connexion apparaît dans la console.** Chrome journalise toute réponse en erreur,
« Failed to load resource: the server responded with a status of 401 », même quand l'application
la traite. Ce n'est pas une exception de l'application.

**Le jeton vit en mémoire.** Un rechargement de la page ferme la session. Le ranger dans un
stockage chiffré, et le renouveler à l'expiration, sont le sujet de la séance 7.

## Pour aller plus loin

**Un test de `AuthCubit` avec un double.** Un `MockAuthRepository` écrit avec `mocktail`,
enregistré dans `getIt` à la place du vrai, puis `blocTest` sur le cubit résolu par le conteneur.
`getIt.reset()` en `tearDown`, sans quoi le test suivant trouve les enregistrements du précédent :
« Type AuthRepository is already registered inside GetIt. » Paquets :
`flutter pub add dev:bloc_test:10.0.0 dev:mocktail:1.0.5`.

**Une dépendance asynchrone.** `SharedPreferences.getInstance()` renvoie un `Future`. L'enregistrer
avec `@preResolve`, puis pré-remplir l'identifiant de l'écran de connexion avec le dernier saisi.
`configureDependencies()` devient alors asynchrone : `main` l'attend, après
`WidgetsFlutterBinding.ensureInitialized()`. Paquet : `flutter pub add shared_preferences:2.5.5`.

## Fin de séance

Committer le travail, puis le pousser sur le fork. Le commit sert aussi à la séance suivante :
`git switch` refuse de changer de branche, ou emporte les modifications en cours, tant qu'elles ne
sont pas committées.

```bash
git add -A
git commit -m "TP 6"
git push -u perso tp06-<noms>
```

Le travail poussé compte pour une petite part de la note du module.

Le corrigé est publié sur `session-06-solution` à l'issue de la séance.
