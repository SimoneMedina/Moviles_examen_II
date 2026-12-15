import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/auth_status.dart';
import '../services/access_code_service.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/status_banner.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _controller = TextEditingController();
  late final AuthViewModel _vm;
  AuthStatus _lastStatus = AuthStatus.initial;

  @override
  void initState() {
    super.initState();
    _vm = context.read<AuthViewModel>();
    _vm.addListener(_onChange);
  }

  void _onChange() {
    final entering =
        _vm.status == AuthStatus.awaitingFace &&
        _lastStatus != AuthStatus.awaitingFace;
    _lastStatus = _vm.status;
    if (entering && mounted) {
      Navigator.of(context).pushNamed('/face');
    }
  }

  @override
  void dispose() {
    _vm.removeListener(_onChange);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final locked = vm.status == AuthStatus.locked;
    final awaitingRetry = vm.status == AuthStatus.facePending;
    final codeEditable = !vm.isBusy && !locked && !awaitingRetry;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Acceso seguro',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Paso 1: código de acceso\nPaso 2: reconocimiento facial',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _controller,
                    enabled: codeEditable,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: AccessCodeService.codeLength,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => vm.submitCode(_controller.text),
                    decoration: const InputDecoration(
                      labelText: 'Código de acceso',
                      prefixIcon: Icon(Icons.pin_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (vm.message != null)
                    StatusBanner(
                      message: vm.message!,
                      isError: vm.isError,
                      loading: vm.isBusy,
                    ),
                  const SizedBox(height: 16),
                  if (awaitingRetry) ...[
                    FilledButton.icon(
                      onPressed: vm.retryFace,
                      icon: const Icon(Icons.face),
                      label: const Text('Reintentar reconocimiento facial'),
                    ),
                    TextButton(
                      onPressed: () {
                        vm.cancelPending();
                        _controller.clear();
                      },
                      child: const Text('Usar otro código'),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: (vm.isBusy || locked)
                          ? null
                          : () => vm.submitCode(_controller.text),
                      icon: const Icon(Icons.login),
                      label: Text(
                        locked
                            ? 'Bloqueado (${vm.lockRemaining} s)'
                            : 'Ingresar',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
