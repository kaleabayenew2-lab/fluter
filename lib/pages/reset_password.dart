import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';
import '../services/api.dart';

final _newPassword = TextEditingController();
final _confirmPassword = TextEditingController();
String? _passwordChangeMessage;

class ResetPasswordPage extends StatefulWidget {
  final String? initialEmail;
  const ResetPasswordPage({super.key, this.initialEmail});
  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  bool? _emailExists;
  bool _emailChecking = false;
  bool? _isTelegramLinked;

  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _newPass = TextEditingController();
  final _adminDefaultPassword = TextEditingController();
  bool _loading = false;
  final List<String> _messages = [];
  bool _viaTelegram = false;
  bool _waitingAdminReset = false;
  String? _adminPassword;
  String? _adminResetPassword;
  Timer? _adminPwdPollTimer;
  String? _adminPasswordCheckMessage;
  String? _message;

  // Password visibility toggles
  bool _newPasswordVisible = false;
  bool _confirmPasswordVisible = false;
  bool _adminDefaultPasswordVisible = false;
  bool _otpPasswordVisible = false;
  bool _telegramNewPasswordVisible = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.trim().isNotEmpty) {
      _email.text = widget.initialEmail!.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkEmailAndTelegram();
      });
    }
    _email.addListener(_onEmailChanged);
  }

  @override
  void dispose() {
    _email.removeListener(_onEmailChanged);
    _email.dispose();
    _otp.dispose();
    _newPass.dispose();
    _adminPwdPollTimer?.cancel();
    super.dispose();
  }

  void _onEmailChanged() {
    _checkEmailAndTelegram();
  }

  void _checkEmailAndTelegram() {
    _checkEmailRegistered();
  }

  Future<void> _checkEmailRegistered() async {
    final val = _email.text.trim();
    if (val.isEmpty || !val.contains('@')) {
      setState(() {
        _emailExists = null;
        _isTelegramLinked = null;
        _emailChecking = false;
      });
      return;
    }
    setState(() {
      _emailChecking = true;
      _emailExists = null;
      _isTelegramLinked = null;
    });
    try {
      final res = await Api.get('/users/check', params: {'email': val});
      setState(() {
        _emailExists = res['exists'] == true;
        _isTelegramLinked = res['telegramLinked'] == true;
        _emailChecking = false;
      });
    } catch (e) {
      setState(() {
        _emailExists = null;
        _isTelegramLinked = null;
        _emailChecking = false;
      });
    }
  }

  void _connectTelegram() {
    final chatIdController = TextEditingController();
    const telegramBotLink = 'https://t.me/Findmed_Ethiopiabot';
    const telegramBotUsername = '@Findmed_Ethiopiabot';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        bool linking = false;
        String? linkError;
        bool? chatIdAvailable;
        bool chatIdChecking = false;

        return StatefulBuilder(
          builder: (context, setState) {
            Future<void> checkChatId(String chatId) async {
              if (chatId.isEmpty) {
                setState(() {
                  chatIdAvailable = null;
                  linkError = null;
                  chatIdChecking = false;
                });
                return;
              }
              setState(() {
                chatIdChecking = true;
                chatIdAvailable = null;
                linkError = null;
              });
              try {
                final res = await Api.get('/users/check-telegram',
                    params: {'chatId': chatId});
                if (res['linked'] == true &&
                    res['email'] != _email.text.trim()) {
                  setState(() {
                    chatIdAvailable = false;
                    linkError =
                        'This chat ID is already linked to another account.';
                    chatIdChecking = false;
                  });
                } else {
                  setState(() {
                    chatIdAvailable = true;
                    linkError = null;
                    chatIdChecking = false;
                  });
                }
              } catch (e) {
                setState(() {
                  chatIdAvailable = null;
                  linkError = 'Failed to check chat ID.';
                  chatIdChecking = false;
                });
              }
            }

            return AlertDialog(
              title: const Text('Connect Telegram'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('1. Open Telegram and search for our bot:'),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(telegramBotLink,
                            style: const TextStyle(color: Colors.blue)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy),
                        tooltip: 'Copy link',
                        onPressed: () {
                          Clipboard.setData(
                              const ClipboardData(text: telegramBotLink));
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Telegram link copied!')));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text('Bot username: '),
                      SelectableText(telegramBotUsername,
                          style: const TextStyle(color: Colors.blue)),
                      IconButton(
                        icon: const Icon(Icons.copy),
                        tooltip: 'Copy username',
                        onPressed: () {
                          Clipboard.setData(
                              const ClipboardData(text: telegramBotUsername));
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Bot username copied!')));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text('2. Start the bot and send /start.'),
                  const SizedBox(height: 10),
                  const Text('3. Enter your Telegram Chat ID below:'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: chatIdController,
                    decoration: InputDecoration(
                      labelText: 'Telegram Chat ID',
                      errorText: linkError,
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: chatIdAvailable == null
                              ? Colors.grey
                              : chatIdAvailable == true
                                  ? Colors.green
                                  : Colors.red,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                          color: chatIdAvailable == null
                              ? Colors.blue
                              : chatIdAvailable == true
                                  ? Colors.green
                                  : Colors.red,
                        ),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      if (v.trim().isNotEmpty) {
                        checkChatId(v.trim());
                      } else {
                        setState(() {
                          chatIdAvailable = null;
                          linkError = null;
                        });
                      }
                    },
                  ),
                  if (chatIdAvailable == true)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('Chat ID is available!',
                          style: TextStyle(color: Colors.green)),
                    ),
                  if (chatIdChecking)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: linking || chatIdAvailable != true
                      ? null
                      : () async {
                          final chatId = chatIdController.text.trim();
                          if (chatId.isEmpty) {
                            setState(() =>
                                linkError = 'Enter your Telegram Chat ID');
                            return;
                          }
                          setState(() {
                            linking = true;
                            linkError = null;
                          });
                          try {
                            // Send only email and chatId to backend; let backend look up phone
                            final telegramUsername = null;
                            final res = await Api.post(
                                '/users/telegram/register-contact', {
                              'email': _email.text.trim(),
                              'chatId': chatId,
                              'telegramUsername': telegramUsername,
                            });
                            if (res['ok'] == true) {
                              setState(() {
                                linking = false;
                                _isTelegramLinked = true;
                              });
                              Navigator.of(ctx).pop();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text(
                                            'Telegram successfully linked!')));
                              }
                            } else {
                              setState(() {
                                linking = false;
                                linkError = res['message'] ??
                                    'Failed to link Telegram.';
                              });
                            }
                          } catch (e) {
                            setState(() {
                              linking = false;
                              linkError = e
                                      .toString()
                                      .contains('already linked')
                                  ? 'This chat ID is already linked to another account.'
                                  : 'Failed to link Telegram.';
                            });
                          }
                        },
                  child: linking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Link Telegram'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _requestAdmin() async {
    setState(() {
      _loading = true;
      _waitingAdminReset = false;
      _adminPassword = null;
      _adminPasswordCheckMessage = null;
      _adminResetPassword = null;
    });
    _adminPwdPollTimer?.cancel();
    try {
      final res = await Api.post(
          '/users/request-admin-reset', {'email': _email.text.trim()});
      if (res['ok'] == true) {
        setState(() {
          _waitingAdminReset = true;
          _message =
              'Waiting for admin to reset your password. Once admin resets, the default password will be shown below.';
          _adminResetPassword = null;
        });
        // Start polling for the generated password
        _adminPwdPollTimer =
            Timer.periodic(const Duration(seconds: 2), (_) async {
          try {
            final user = await Api.get('/users/check',
                params: {'email': _email.text.trim()}) as Map<String, dynamic>;
            final pwd = user['adminResetPassword'];
            final expires = user['adminResetPasswordExpires'];
            if (pwd != null && expires != null) {
              final expiry = DateTime.tryParse(expires);
              final now = DateTime.now();
              if (expiry != null && now.isBefore(expiry)) {
                setState(() {
                  _adminResetPassword = pwd;
                });
                _adminPwdPollTimer?.cancel();
              }
            }
          } catch (_) {}
        });
      } else {
        setState(() {
          _message = res['message'] ?? 'Failed to request admin reset.';
        });
      }
    } catch (e) {
      setState(() {
        _message = 'Failed to request admin reset.';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _checkAdminDefaultPassword() async {
    setState(() {
      _loading = true;
      _adminPasswordCheckMessage = null;
    });
    try {
      final res = await Api.post('/users/login', {
        'email': _email.text.trim(),
        'password': _adminDefaultPassword.text.trim(),
      });
      if (res['token'] != null) {
        setState(() {
          _adminPasswordCheckMessage =
              'Default password is correct! You are now logged in.';
        });
        await Future.delayed(const Duration(milliseconds: 800));
        if (mounted) {
          Navigator.of(context).pop(); // Go back to login page
        }
      } else {
        setState(() {
          _adminPasswordCheckMessage = 'Default password is incorrect.';
        });
      }
    } catch (e) {
      setState(() {
        _adminPasswordCheckMessage = 'Default password is incorrect.';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _requestReset() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    final emailVal = _email.text.trim();
    if (emailVal.isEmpty || !emailVal.contains('@')) {
      setState(() {
        _message = 'Enter a valid email before requesting reset.';
        _loading = false;
        _viaTelegram = false;
      });
      return;
    }
    try {
      final res =
          await Api.post('/users/request-reset', {'email': _email.text.trim()});
      final via = res['via'] as String? ?? 'none';
      final ok = res['ok'] == true;
      final chatId = res['telegramChatId'] ?? '';
      final uname = res['telegramUsername'] ?? '';

      if (via == 'telegram' && ok) {
        setState(() {
          _viaTelegram = true;
          _message = uname != ''
              ? 'Reset code sent to @$uname on Telegram. Check your Telegram messages for the OTP.'
              : 'Reset code sent to your Telegram (chat id: $chatId). Check your Telegram messages for the OTP.';
        });
      } else if (via == 'telegram' && !ok) {
        setState(() {
          _viaTelegram = false;
          _message = res['message'] ??
              'Failed to deliver OTP via Telegram. Contact admin.';
        });
      } else {
        setState(() {
          _viaTelegram = false;
          _message = res['message'] ??
              'User not linked to Telegram. Please contact admin to reset your password.';
        });
      }
    } catch (e) {
      String msg = e.toString();
      try {
        var raw = msg.replaceFirst('Exception: ', '').trim();
        final parsed = jsonDecode(raw);
        if (parsed is Map && parsed['message'] != null) {
          msg = parsed['message'].toString();
        } else {
          msg = raw;
        }
      } catch (_) {}
      setState(() {
        _message = 'Request failed: $msg';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _confirmReset() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final res = await Api.post('/users/confirm-reset', {
        'email': _email.text.trim(),
        'otp': _otp.text.trim(),
        'newPassword': _newPass.text
      });
      if (res['ok'] == true) {
        setState(() {
          _message = 'Password reset successful. Please login.';
        });
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) Navigator.of(context).pop();
      } else {
        setState(() {
          _message = res.toString();
        });
      }
    } catch (e) {
      setState(() {
        _message = e.toString();
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _changeAndSavePassword() async {
    setState(() {
      _loading = true;
      _passwordChangeMessage = null;
    });
    final newPwd = _newPassword.text.trim();
    final confirmPwd = _confirmPassword.text.trim();
    if (newPwd.isEmpty || confirmPwd.isEmpty) {
      _showMessage('Please enter both password fields.', duration: 3);
      setState(() {
        _loading = false;
      });
      return;
    }
    if (newPwd != confirmPwd) {
      _showMessage('Passwords do not match.', duration: 3);
      setState(() {
        _loading = false;
      });
      return;
    }
    try {
      // Authenticate with admin default password
      final loginRes = await Api.post('/users/login', {
        'email': _email.text.trim(),
        'password': _adminDefaultPassword.text.trim(),
      });
      if (loginRes['token'] != null && loginRes['id'] != null) {
        // Update password, send token in headers
        final updateRes = await Api.post(
          '/users/profile',
          {
            'id': loginRes['id'],
            'password': newPwd,
          },
          headers: {'Authorization': 'Bearer ${loginRes['token']}'},
        );
        if ((updateRes['ok'] == true) || (updateRes['token'] != null)) {
          // Password changed, redirect immediately to login
          if (mounted) {
            Navigator.of(context).pop();
          }
        } else {
          _showMessage('Failed to update password.', duration: 3);
        }
      } else {
        _showMessage('Default password is incorrect.', duration: 3);
      }
    } catch (e) {
      String msg = e.toString();
      if (msg.contains('Invalid credentials')) {
        _showMessage('Default password is incorrect.', duration: 3);
      } else {
        _showMessage('Error: $msg', duration: 3);
      }
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  void _showMessage(String msg, {int duration = 3}) {
    setState(() {
      _messages.add(msg);
    });
    Future.delayed(Duration(seconds: duration), () {
      if (mounted) {
        setState(() {
          _messages.remove(msg);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextFormField(
                controller: _email,
                decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            if (_emailChecking)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 8),
                    Text('Checking email...'),
                  ],
                ),
              )
            else if (_emailExists == true && _isTelegramLinked == true)
              Column(
                children: [
                  ElevatedButton(
                    onPressed: _loading ? null : _requestReset,
                    child: const Text('Request Reset'),
                  ),
                  const SizedBox(height: 12),
                ],
              )
            else if (_emailExists == true && _isTelegramLinked == false)
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _loading ? null : _connectTelegram,
                          child: const Text('Connect Telegram'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _loading ? null : _requestAdmin,
                          child: const Text('Request Admin'),
                        ),
                      ),
                    ],
                  ),
                  if (_waitingAdminReset) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Waiting for admin to reset your password. Once admin resets, the default password will be shown below.',
                      style: TextStyle(color: Colors.orange),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _loading ? null : _requestAdmin,
                      child: const Text('Get Default Password'),
                    ),
                    const SizedBox(height: 12),
                    if (_adminResetPassword != null) ...[
                      Row(
                        children: [
                          const Text('Default password: ',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          SelectableText(_adminResetPassword!,
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue)),
                          IconButton(
                            icon: const Icon(Icons.copy),
                            tooltip: 'Copy password',
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: _adminResetPassword!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Password copied!')));
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _adminDefaultPassword,
                        decoration: InputDecoration(
                          labelText: 'Enter Default Password',
                          suffixIcon: IconButton(
                            icon: Icon(_adminDefaultPasswordVisible
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () {
                              setState(() {
                                _adminDefaultPasswordVisible =
                                    !_adminDefaultPasswordVisible;
                              });
                            },
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: _adminPasswordCheckMessage == 'valid'
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: _adminPasswordCheckMessage == 'valid'
                                  ? Colors.green
                                  : Colors.blue,
                            ),
                          ),
                        ),
                        obscureText: !_adminDefaultPasswordVisible,
                        onChanged: (val) async {
                          if (val.trim().isEmpty) {
                            setState(() {
                              _adminPasswordCheckMessage = null;
                            });
                            return;
                          }
                          setState(() {
                            _loading = true;
                          });
                          try {
                            final res = await Api.post('/users/login', {
                              'email': _email.text.trim(),
                              'password': val.trim(),
                            });
                            if (res['token'] != null) {
                              setState(() {
                                _adminPasswordCheckMessage = 'valid';
                              });
                            } else {
                              setState(() {
                                _adminPasswordCheckMessage = 'invalid';
                              });
                            }
                          } catch (_) {
                            setState(() {
                              _adminPasswordCheckMessage = 'invalid';
                            });
                          } finally {
                            setState(() {
                              _loading = false;
                            });
                          }
                        },
                      ),
                      if (_adminPasswordCheckMessage == 'valid') ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _newPassword,
                          decoration: InputDecoration(
                            labelText: 'New Password',
                            suffixIcon: IconButton(
                              icon: Icon(_newPasswordVisible
                                  ? Icons.visibility
                                  : Icons.visibility_off),
                              onPressed: () {
                                setState(() {
                                  _newPasswordVisible = !_newPasswordVisible;
                                });
                              },
                            ),
                          ),
                          obscureText: !_newPasswordVisible,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _confirmPassword,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            suffixIcon: IconButton(
                              icon: Icon(_confirmPasswordVisible
                                  ? Icons.visibility
                                  : Icons.visibility_off),
                              onPressed: () {
                                setState(() {
                                  _confirmPasswordVisible =
                                      !_confirmPasswordVisible;
                                });
                              },
                            ),
                          ),
                          obscureText: !_confirmPasswordVisible,
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: _loading ? null : _changeAndSavePassword,
                          child: const Text('Change and Save Password'),
                        ),
                      ],
                      if (_passwordChangeMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _passwordChangeMessage!,
                          style: TextStyle(
                            color: _passwordChangeMessage!.contains('success')
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ],
                    ] else ...[
                      const CircularProgressIndicator(strokeWidth: 2),
                    ],
                  ],
                  if (_isTelegramLinked == true) ...[
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loading ? null : _requestReset,
                      child: const Text('Reset via Telegram'),
                    ),
                  ],
                ],
              )
            else if (_emailExists == false)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Email not registered',
                    style: TextStyle(color: Colors.red)),
              ),
            if (_viaTelegram) ...[
              TextFormField(
                controller: _otp,
                decoration: InputDecoration(
                  labelText: 'OTP code',
                  suffixIcon: IconButton(
                    icon: Icon(_otpPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off),
                    onPressed: () {
                      setState(() {
                        _otpPasswordVisible = !_otpPasswordVisible;
                      });
                    },
                  ),
                ),
                obscureText: !_otpPasswordVisible,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _newPass,
                decoration: InputDecoration(
                  labelText: 'New password',
                  suffixIcon: IconButton(
                    icon: Icon(_telegramNewPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off),
                    onPressed: () {
                      setState(() {
                        _telegramNewPasswordVisible =
                            !_telegramNewPasswordVisible;
                      });
                    },
                  ),
                ),
                obscureText: !_telegramNewPasswordVisible,
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _loading ? null : _confirmReset,
                    child: const Text('Confirm Reset'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _loading ? null : _requestReset,
                    child: const Text('Resend OTP'),
                  ),
                ),
              ]),
            ] else if (_message != null &&
                !_viaTelegram &&
                _message!.toLowerCase().contains('not linked to telegram')) ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _loading ? null : _connectTelegram,
                      child: const Text('Connect Telegram'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _loading ? null : _requestAdmin,
                      child: const Text('Request Admin'),
                    ),
                  ),
                ],
              ),
            ],
            if (_messages.isNotEmpty) ...[
              const SizedBox(height: 12),
              Column(
                children: _messages
                    .map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: AnimatedOpacity(
                            opacity: 1.0,
                            duration: const Duration(milliseconds: 300),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 8, horizontal: 12),
                              decoration: BoxDecoration(
                                color: _viaTelegram
                                    ? Colors.green.shade100
                                    : Colors.red.shade100,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                m,
                                style: TextStyle(
                                  color:
                                      _viaTelegram ? Colors.green : Colors.red,
                                ),
                              ),
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
