import 'package:material_ui/material_ui.dart';

/// Formulaire de connexion : identifiant, mot de passe, bouton.
///
/// Widget fourni ; il n'est pas l'objet du TP. Les formulaires ont été traités
/// en séance 2. Le formulaire ne connaît ni le service ni les jetons : il
/// valide la saisie, puis la remet à [onSubmit].
///
/// L'écran qui l'accueille décide du reste : [busy] désactive le formulaire
/// pendant la connexion, [errorText] affiche la raison d'un refus.
class LoginForm extends StatefulWidget {
  const LoginForm({
    required this.onSubmit,
    this.busy = false,
    this.errorText,
    super.key,
  });

  /// Appelé avec la saisie, une fois celle-ci validée.
  final void Function(String username, String password) onSubmit;

  /// Vrai pendant la connexion : les champs et le bouton sont désactivés.
  final bool busy;

  /// Message affiché sous le bouton, ou rien.
  final String? errorText;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      widget.onSubmit(
        _usernameController.text.trim(),
        _passwordController.text,
      );
    }
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Champ obligatoire' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorText = widget.errorText;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _usernameController,
            enabled: !widget.busy,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Identifiant',
              hintText: 'prenom.nom',
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            validator: _required,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordController,
            enabled: !widget.busy,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Mot de passe',
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            validator: _required,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: widget.busy ? null : _submit,
            child: widget.busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Se connecter'),
          ),
          if (errorText != null) ...[
            const SizedBox(height: 16),
            Text(
              errorText,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
