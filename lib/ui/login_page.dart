import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pantry/blocs/auth_cubit.dart';
import 'package:pantry/ui/widgets/login_form.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Connexion')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          BlocConsumer<AuthCubit, AuthState>(
            listener: (context, state) {
              if (state is SignedIn) {
                context.go('/');
              }
            },
            builder: (context, state) {
              return LoginForm(
                onSubmit: context.read<AuthCubit>().signIn, // on transmet les deux valeurs au cubit
                busy: state is SigningIn,                   // les champs et le bouton sont désactivés pendant l’appel
                errorText: state is SignedOut ? state.errorText : null, // la raison du refus apparaît sous le bouton
              );
            },
          ),
        ],
      ),
    );
  }

}
