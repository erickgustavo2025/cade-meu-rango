import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/api_client.dart';
import '../services/auth_session.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/server_waking_notice.dart';

enum _AuthMode { login, firstAccess, registration }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});
  final AuthSession session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _enrollment = TextEditingController();
  final _email = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmation = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  DateTime? _birthDate;
  String? _setupToken;
  Map<String, dynamic>? _student;
  bool _loading = false;
  bool _hidePassword = true;
  bool _hideNewPassword = true;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    _enrollment.dispose();
    _email.dispose();
    _newPassword.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_mode == _AuthMode.firstAccess && _birthDate == null) {
      _message('Informe sua data de nascimento.');
      return;
    }
    setState(() => _loading = true);
    try {
      switch (_mode) {
        case _AuthMode.login:
          await widget.session.login(_identifier.text, _password.text);
          return;
        case _AuthMode.firstAccess:
          final response = await widget.session.beginFirstAccess(
            _enrollment.text,
            DateFormat('yyyy-MM-dd').format(_birthDate!),
          );
          if (!mounted) return;
          setState(() {
            _setupToken = response['setupToken'] as String;
            _student = Map<String, dynamic>.from(response['student'] as Map);
            _mode = _AuthMode.registration;
          });
          return;
        case _AuthMode.registration:
          await widget.session.completeRegistration(
            setupToken: _setupToken!,
            email: _email.text,
            password: _newPassword.text,
          );
          return;
      }
    } on ApiException catch (error) {
      if (mounted) _message(error.message);
    } on ConnectionException catch (error) {
      if (mounted) _message(error.toString());
    } catch (_) {
      if (mounted) _message('Algo deu errado. Tente de novo.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      locale: const Locale('pt', 'BR'),
      initialDate: _birthDate ?? DateTime(now.year - 16, now.month, now.day),
      firstDate: DateTime(1990),
      lastDate: now,
      helpText: 'DATA DE NASCIMENTO',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
    );
    if (date != null) setState(() => _birthDate = date);
  }

  void _changeMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      if (mode != _AuthMode.registration) {
        _setupToken = null;
        _student = null;
      }
    });
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _LoginBackdrop()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 36),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 470),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: RangoLogo()),
                      const SizedBox(height: 26),
                      if (widget.session.notice != null) ...[
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            widget.session.notice!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: RangoColors.cream,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: RangoColors.charcoal.withValues(alpha: .96),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: const Color(0xFF3A312B)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x66000000),
                              blurRadius: 30,
                              offset: Offset(0, 16),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Column(
                              key: ValueKey(_mode),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_mode != _AuthMode.registration)
                                  _ModeSelector(
                                    mode: _mode,
                                    onChanged: _loading ? null : _changeMode,
                                  ),
                                const SizedBox(height: 24),
                                if (_mode == _AuthMode.login) _loginFields(),
                                if (_mode == _AuthMode.firstAccess)
                                  _firstAccessFields(),
                                if (_mode == _AuthMode.registration)
                                  _registrationFields(),
                                const SizedBox(height: 22),
                                FilledButton.icon(
                                  onPressed: _loading ? null : _submit,
                                  icon: _loading
                                      ? const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Icon(_submitIcon),
                                  label: Text(_loading ? 'Aguarde...' : _submitLabel),
                                ),
                                if (_mode == _AuthMode.registration) ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: _loading
                                        ? null
                                        : () => _changeMode(_AuthMode.firstAccess),
                                    child: const Text('Voltar ao primeiro acesso'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      ServerWakingNotice(waker: widget.session.waker),
                      const SizedBox(height: 16),
                      const Text(
                        'Gestão e representantes entram com usuário e senha. '
                        'Alunos usam “Primeiro acesso” antes do primeiro login.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: RangoColors.muted, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginFields() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('BORA PRO RANGO.', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text(
            'Entre com matrícula, e-mail ou usuário.',
            style: TextStyle(color: RangoColors.muted),
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: _identifier,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Matrícula, e-mail ou usuário',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: (value) => value == null || value.trim().length < 3
                ? 'Informe seu acesso'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: _hidePassword,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Senha',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: _passwordValidator,
          ),
        ],
      );

  Widget _firstAccessFields() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('SEU PRIMEIRO ACESSO.', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text(
            'Vamos localizar seu cadastro antes de criar a senha.',
            style: TextStyle(color: RangoColors.muted),
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: _enrollment,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Matrícula',
              prefixIcon: Icon(Icons.numbers_rounded),
            ),
            validator: (value) => value == null || value.trim().length < 3
                ? 'Informe sua matrícula'
                : null,
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: _loading ? null : _pickBirthDate,
            borderRadius: BorderRadius.circular(16),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Data de nascimento',
                prefixIcon: Icon(Icons.cake_outlined),
                suffixIcon: Icon(Icons.calendar_month_outlined),
              ),
              child: Text(
                _birthDate == null
                    ? 'Toque para escolher'
                    : DateFormat('dd/MM/yyyy').format(_birthDate!),
                style: TextStyle(
                  color: _birthDate == null ? RangoColors.muted : RangoColors.cream,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );

  Widget _registrationFields() {
    final rawName = _student?['name']?.toString() ?? 'Aluno';
    final classroom = _student?['classroom'] as Map?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.verified_user_rounded, color: RangoColors.success, size: 38),
        const SizedBox(height: 12),
        Text('CADASTRO ENCONTRADO.', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          '${friendlyName(rawName)}\n${classroom?['name'] ?? ''}',
          style: const TextStyle(color: RangoColors.muted, height: 1.4),
        ),
        const SizedBox(height: 22),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'Seu e-mail',
            prefixIcon: Icon(Icons.alternate_email_rounded),
          ),
          validator: (value) {
            final email = value?.trim() ?? '';
            return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                ? null
                : 'Informe um e-mail válido';
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _newPassword,
          obscureText: _hideNewPassword,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          decoration: InputDecoration(
            labelText: 'Crie uma senha',
            helperText: 'Mínimo de 8 caracteres, com letra e número',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              onPressed: () => setState(
                () => _hideNewPassword = !_hideNewPassword,
              ),
              icon: Icon(
                _hideNewPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          validator: _passwordValidator,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _confirmation,
          obscureText: true,
          onFieldSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
            labelText: 'Repita a senha',
            prefixIcon: Icon(Icons.check_circle_outline_rounded),
          ),
          validator: (value) => value != _newPassword.text
              ? 'As senhas não são iguais'
              : null,
        ),
      ],
    );
  }

  String? _passwordValidator(String? value) {
    final password = value ?? '';
    if (password.length < 8) return 'Use pelo menos 8 caracteres';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Inclua pelo menos uma letra e um número';
    }
    return null;
  }

  String get _submitLabel => switch (_mode) {
        _AuthMode.login => 'Entrar',
        _AuthMode.firstAccess => 'Localizar meu cadastro',
        _AuthMode.registration => 'Criar conta e entrar',
      };

  IconData get _submitIcon => switch (_mode) {
        _AuthMode.login => Icons.arrow_forward_rounded,
        _AuthMode.firstAccess => Icons.search_rounded,
        _AuthMode.registration => Icons.check_rounded,
      };
}

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.mode, required this.onChanged});

  final _AuthMode mode;
  final ValueChanged<_AuthMode>? onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: RangoColors.ink,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            _item(context, 'Entrar', _AuthMode.login),
            _item(context, 'Primeiro acesso', _AuthMode.firstAccess),
          ],
        ),
      );

  Widget _item(BuildContext context, String label, _AuthMode value) {
    final selected = mode == value;
    return Expanded(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(value),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? RangoColors.orange : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : RangoColors.muted,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(1.15, -1.05),
            radius: 1.15,
            colors: [Color(0xFF522004), RangoColors.ink],
          ),
        ),
        child: CustomPaint(painter: _GridPainter()),
      );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: .025)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
