import 'package:flutter/material.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/form_validators.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:provider/provider.dart';

enum AuthFormMode { login, register }

class LoginRegisterScreen extends StatefulWidget {
  const LoginRegisterScreen({
    super.key,
    this.initialMode = AuthFormMode.login,
  });

  final AuthFormMode initialMode;

  @override
  State<LoginRegisterScreen> createState() => _LoginRegisterScreenState();
}

class _LoginRegisterScreenState extends State<LoginRegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  late AuthFormMode _mode;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  bool get _isRegisterMode => _mode == AuthFormMode.register;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _switchMode(AuthFormMode nextMode) {
    if (_mode == nextMode) {
      return;
    }

    FocusScope.of(context).unfocus();
    context.read<AuthProvider>().clearError();

    setState(() {
      _mode = nextMode;
      _autovalidateMode = AutovalidateMode.disabled;
      _obscurePassword = true;
      _obscureConfirmPassword = true;
      _confirmPasswordController.clear();
    });

    _formKey.currentState?.reset();
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();

    final authProvider = context.read<AuthProvider>();
    authProvider.clearError();

    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final bool isSuccess;
    if (_isRegisterMode) {
      isSuccess = await authProvider.register(
        fullName: _fullNameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      isSuccess = await authProvider.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }

    if (!mounted) {
      return;
    }

    if (isSuccess) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _isRegisterMode
                  ? 'Pendaftaran berhasil! Selamat datang di ${AppConstants.appName}.'
                  : 'Berhasil masuk! Selamat datang kembali.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _onFieldChanged(String _) {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.errorMessage != null) {
      authProvider.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final authProvider = context.watch<AuthProvider>();
    final isLoading = authProvider.isLoading;
    final errorMessage = authProvider.errorMessage;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BrandHeader(
                    colorScheme: colorScheme,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: AutofillGroup(
                        child: Form(
                          key: _formKey,
                          autovalidateMode: _autovalidateMode,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SegmentedButton<AuthFormMode>(
                                key: const Key('auth_mode_segmented_button'),
                                segments: const [
                                  ButtonSegment<AuthFormMode>(
                                    value: AuthFormMode.login,
                                    label: Text('Masuk'),
                                    icon: Icon(Icons.login_rounded),
                                  ),
                                  ButtonSegment<AuthFormMode>(
                                    value: AuthFormMode.register,
                                    label: Text('Daftar'),
                                    icon: Icon(Icons.person_add_alt_1_rounded),
                                  ),
                                ],
                                selected: <AuthFormMode>{_mode},
                                onSelectionChanged: isLoading
                                    ? null
                                    : (selection) {
                                        if (selection.isNotEmpty) {
                                          _switchMode(selection.first);
                                        }
                                      },
                              ),
                              const SizedBox(height: 20),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: Column(
                                  key: ValueKey<AuthFormMode>(_mode),
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isRegisterMode
                                          ? 'Buat Akun Baru'
                                          : 'Masuk ke Akun Anda',
                                      style: textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _isRegisterMode
                                          ? 'Daftar untuk mulai mencatat asupan air dan aktivitas olahragamu.'
                                          : 'Lanjutkan target hidrasi dan langkah harianmu hari ini.',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (errorMessage != null) ...[
                                const SizedBox(height: 16),
                                _AuthMessageBanner(
                                  message: errorMessage,
                                  onDismiss: authProvider.clearError,
                                ),
                              ],
                              const SizedBox(height: 20),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeInOut,
                                child: _isRegisterMode
                                    ? Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 16),
                                        child: TextFormField(
                                          key: const Key(
                                            'auth_full_name_field',
                                          ),
                                          controller: _fullNameController,
                                          enabled: !isLoading,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [
                                            AutofillHints.name,
                                          ],
                                          decoration: const InputDecoration(
                                            labelText: 'Nama Lengkap',
                                            hintText: 'Contoh: Bagus Brihaspati',
                                            prefixIcon: Icon(
                                              Icons.person_outline_rounded,
                                            ),
                                          ),
                                          validator:
                                              FormValidators.validateFullName,
                                          onChanged: _onFieldChanged,
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              TextFormField(
                                key: const Key('auth_email_field'),
                                controller: _emailController,
                                enabled: !isLoading,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  hintText: 'nama@email.com',
                                  prefixIcon: Icon(Icons.email_outlined),
                                ),
                                validator: FormValidators.validateEmail,
                                onChanged: _onFieldChanged,
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                key: const Key('auth_password_field'),
                                controller: _passwordController,
                                enabled: !isLoading,
                                obscureText: _obscurePassword,
                                textInputAction: _isRegisterMode
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                autofillHints: _isRegisterMode
                                    ? const [AutofillHints.newPassword]
                                    : const [AutofillHints.password],
                                decoration: InputDecoration(
                                  labelText: 'Kata Sandi',
                                  hintText: 'Minimal 6 karakter',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    key: const Key(
                                      'auth_toggle_password_visibility',
                                    ),
                                    tooltip: _obscurePassword
                                        ? 'Tampilkan kata sandi'
                                        : 'Sembunyikan kata sandi',
                                    onPressed: isLoading
                                        ? null
                                        : () {
                                            setState(() {
                                              _obscurePassword =
                                                  !_obscurePassword;
                                            });
                                          },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: FormValidators.validatePassword,
                                onChanged: _onFieldChanged,
                                onFieldSubmitted: _isRegisterMode
                                    ? null
                                    : (_) => _handleSubmit(),
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeInOut,
                                child: _isRegisterMode
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 16),
                                        child: TextFormField(
                                          key: const Key(
                                            'auth_confirm_password_field',
                                          ),
                                          controller:
                                              _confirmPasswordController,
                                          enabled: !isLoading,
                                          obscureText: _obscureConfirmPassword,
                                          textInputAction: TextInputAction.done,
                                          autofillHints: const [
                                            AutofillHints.newPassword,
                                          ],
                                          decoration: InputDecoration(
                                            labelText: 'Konfirmasi Kata Sandi',
                                            hintText: 'Ulangi kata sandi',
                                            prefixIcon: const Icon(
                                              Icons.verified_user_outlined,
                                            ),
                                            suffixIcon: IconButton(
                                              key: const Key(
                                                'auth_toggle_confirm_password_visibility',
                                              ),
                                              tooltip: _obscureConfirmPassword
                                                  ? 'Tampilkan konfirmasi kata sandi'
                                                  : 'Sembunyikan konfirmasi kata sandi',
                                              onPressed: isLoading
                                                  ? null
                                                  : () {
                                                      setState(() {
                                                        _obscureConfirmPassword =
                                                            !_obscureConfirmPassword;
                                                      });
                                                    },
                                              icon: Icon(
                                                _obscureConfirmPassword
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                          .visibility_off_outlined,
                                              ),
                                            ),
                                          ),
                                          validator: (value) => FormValidators
                                              .validateConfirmPassword(
                                                value,
                                                _passwordController.text,
                                              ),
                                          onChanged: _onFieldChanged,
                                          onFieldSubmitted: (_) =>
                                              _handleSubmit(),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 24),
                              FilledButton(
                                key: const Key('auth_submit_button'),
                                onPressed: isLoading ? null : _handleSubmit,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: isLoading
                                    ? Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: colorScheme.primary,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            _isRegisterMode
                                                ? 'Mendaftarkan akun...'
                                                : 'Sedang masuk...',
                                          ),
                                        ],
                                      )
                                    : Text(
                                        _isRegisterMode
                                            ? 'Daftar Akun'
                                            : 'Masuk',
                                      ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                children: [
                                  Text(
                                    _isRegisterMode
                                        ? 'Sudah punya akun?'
                                        : 'Belum punya akun?',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  TextButton(
                                    key: const Key('auth_toggle_mode_button'),
                                    onPressed: isLoading
                                        ? null
                                        : () => _switchMode(
                                            _isRegisterMode
                                                ? AuthFormMode.login
                                                : AuthFormMode.register,
                                          ),
                                    child: Text(
                                      _isRegisterMode
                                          ? 'Masuk di sini'
                                          : 'Daftar sekarang',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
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

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.colorScheme,
    required this.textTheme,
  });

  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [AppTheme.hydrationBlue, AppTheme.activityGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(
            Icons.water_drop_rounded,
            size: 40,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          AppConstants.appName,
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          AppConstants.appTagline,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _AuthMessageBanner extends StatelessWidget {
  const _AuthMessageBanner({
    required this.message,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onDismiss;

  bool get _isVerificationInfo =>
      message.toLowerCase().startsWith('pendaftaran berhasil');

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final backgroundColor = _isVerificationInfo
        ? colorScheme.secondaryContainer
        : colorScheme.errorContainer;
    final foregroundColor = _isVerificationInfo
        ? colorScheme.onSecondaryContainer
        : colorScheme.onErrorContainer;

    return Container(
      key: const Key('auth_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _isVerificationInfo
                ? Icons.mark_email_read_outlined
                : Icons.error_outline_rounded,
            color: foregroundColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tutup pesan',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}
