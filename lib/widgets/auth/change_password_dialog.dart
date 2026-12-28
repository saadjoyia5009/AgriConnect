import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthProvider auth, LanguageProvider lang) async {
    if (auth.isChangingPassword) return;
    if (_current.text.isEmpty || _new.text.isEmpty || _confirm.text.isEmpty) {
      setState(() => _error = lang.t('pleaseEnterNewPassword'));
      return;
    }
    if (_new.text != _confirm.text) {
      setState(() => _error = lang.t('passwordsDoNotMatch'));
      return;
    }
    setState(() => _error = null);
    final success = await auth.changePassword(
      currentPassword: _current.text,
      newPassword: _new.text,
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() => _error = auth.passwordChangeError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final lang = context.watch<LanguageProvider>();
    return PopScope(
      canPop: !auth.isChangingPassword,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        title: Text(lang.t('changePassword')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (controller, label) in [
              (_current, 'currentPassword'),
              (_new, 'newPassword'),
              (_confirm, 'confirmPassword'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: controller,
                  obscureText: true,
                  enabled: !auth.isChangingPassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(labelText: lang.t(label)),
                ),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: auth.isChangingPassword
                ? null
                : () => Navigator.pop(context, false),
            child: Text(lang.t('cancel')),
          ),
          ElevatedButton(
            onPressed: auth.isChangingPassword
                ? null
                : () => _submit(auth, lang),
            child: auth.isChangingPassword
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(lang.t('update')),
          ),
        ],
      ),
    );
  }
}
