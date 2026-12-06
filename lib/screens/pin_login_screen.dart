import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme.dart';
import 'pos_screen.dart';

class PinLoginScreen extends StatefulWidget {
  const PinLoginScreen({super.key});

  @override
  State<PinLoginScreen> createState() => _PinLoginScreenState();
}

class _PinLoginScreenState extends State<PinLoginScreen> {
  final _pin = TextEditingController();
  final _focus = FocusNode();
  String _error = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _pin.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _key(String value) {
    setState(() {
      _error = '';
      if (value == 'back') {
        if (_pin.text.isNotEmpty) _pin.text = _pin.text.substring(0, _pin.text.length - 1);
      } else if (_pin.text.length < 8) {
        _pin.text += value;
      }
      _pin.selection = TextSelection.collapsed(offset: _pin.text.length);
    });
  }

  Future<void> _login() async {
    final user = await DatabaseHelper.instance.authenticate(_pin.text);
    if (!mounted) return;
    if (user == null) {
      setState(() {
        _error = 'PIN not recognized.';
        _pin.clear();
      });
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => PosScreen(user: user)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RawKeyboardListener(
        focusNode: _focus,
        onKey: (event) {
          if (event is! RawKeyDownEvent) return;
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.backspace) _key('back');
          for (var digit = 0; digit <= 9; digit++) {
            if (key == LogicalKeyboardKey(0x00000030 + digit) ||
                key == LogicalKeyboardKey(0x0000001000000030 + digit)) _key('$digit');
          }
          if (key == LogicalKeyboardKey.enter) _login();
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Card(
              margin: const EdgeInsets.all(24),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.point_of_sale, size: 44, color: QuickTillTheme.text),
                    const SizedBox(height: 12),
                    const Text('QuickTill', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text('Enter your staff PIN', style: TextStyle(color: QuickTillTheme.secondary)),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _pin,
                      obscureText: true,
                      readOnly: true,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, letterSpacing: 12),
                      decoration: const InputDecoration(hintText: '••••'),
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(_error, style: const TextStyle(color: QuickTillTheme.danger, fontWeight: FontWeight.w700)),
                    ],
                    const SizedBox(height: 16),
                    GridView.count(
                      shrinkWrap: true,
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.35,
                      children: [
                        for (final value in ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'back', '0', 'ok'])
                          SizedBox(
                            height: 56,
                            child: OutlinedButton(
                              onPressed: value == 'ok'
                                  ? _login
                                  : () => _key(value),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(56, 56),
                                backgroundColor: value == 'ok' ? QuickTillTheme.cash : QuickTillTheme.muted,
                                foregroundColor: value == 'ok' ? Colors.white : QuickTillTheme.text,
                              ),
                              child: value == 'back'
                                  ? const Icon(Icons.backspace_outlined)
                                  : value == 'ok'
                                      ? const Icon(Icons.arrow_forward)
                                      : Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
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
      ),
    );
  }
}
