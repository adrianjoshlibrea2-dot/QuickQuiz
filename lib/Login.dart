import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _nameController = TextEditingController(); 
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  
  bool _isLogin = true;
  bool _isPasswordVisible = false; 
  bool _isLoading = false; 
  String _errorMessage = '';

  // --- NEW: Premium Luxury Palette (Dark Mode) ---
  final Color backgroundColor = const Color.fromARGB(255, 8, 44, 27); // Pure Rich Black
  final Color accentColor = const Color(0xFFD4AF37); // Metallic Premium Gold
  final Color cardColor = const Color(0xFF1A1A1A); // Sleek Dark Charcoal
  final Color inputFillColor = const Color(0xFF262626); // Slightly lighter for inputs

  Future<void> _submit() async {
    setState(() {
      _errorMessage = '';
      _isLoading = true;
    });

    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        if (_nameController.text.trim().isEmpty) {
          throw FirebaseAuthException(code: 'missing-name', message: 'Please enter a Display Name.');
        }

        UserCredential cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        await cred.user?.updateDisplayName(_nameController.text.trim());
        await cred.user?.reload();
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? 'An error occurred';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // --- FORGOT PASSWORD DIALOG ---
  Future<void> _showForgotPasswordDialog() async {
    final resetEmailController = TextEditingController(text: _emailController.text.trim());

    await showDialog(
      context: context,
      builder: (context) {
        bool isSending = false;
        String localError = '';

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: cardColor, 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: accentColor.withOpacity(0.3))),
              title: const Text('Reset Password', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Enter your email address and we will send you a secure link to reset your password.', 
                    style: TextStyle(color: Colors.white70, fontSize: 14)
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: resetEmailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: Colors.white), // White text for dark mode
                    decoration: InputDecoration(
                      hintText: 'Email Address',
                      hintStyle: const TextStyle(color: Colors.white54),
                      prefixIcon: Icon(Icons.email_outlined, color: accentColor), 
                      filled: true,
                      fillColor: inputFillColor,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    ),
                  ),
                  if (localError.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(localError, style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                  ]
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                isSending
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20), 
                        child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: accentColor))
                      )
                    : ElevatedButton(
                        onPressed: () async {
                          final email = resetEmailController.text.trim();
                          if (email.isEmpty) {
                            setDialogState(() => localError = 'Please enter an email address.');
                            return;
                          }
                          
                          setDialogState(() {
                            isSending = true;
                            localError = '';
                          });

                          try {
                            await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
                            
                            if (context.mounted) {
                              Navigator.pop(context); 
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Password reset link sent! Check your inbox.'), 
                                  backgroundColor: Colors.green
                                ),
                              );
                            }
                          } on FirebaseAuthException catch (e) {
                            setDialogState(() {
                              isSending = false;
                              if (e.code == 'user-not-found') {
                                localError = 'No account found for that email.';
                              } else if (e.code == 'invalid-email') {
                                localError = 'Please enter a valid email format.';
                              } else {
                                localError = e.message ?? 'An error occurred.';
                              }
                            });
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentColor, 
                          foregroundColor: Colors.black, // Black text on Gold button
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                        ),
                        child: const Text('Send Link', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
              ],
            );
          }
        );
      }
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView( 
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  
                  // --- Branding & Header ---
                  Icon(Icons.style, size: 80, color: accentColor), // Gold Icon
                  const SizedBox(height: 16),
                  const Text(
                    'QuickZ',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Color.fromARGB(255, 192, 190, 57), letterSpacing: 2),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _isLogin ? 'Welcome back! Ready to play?' : 'Join the fun and start learning!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, color: Colors.white70), 
                  ),
                  const SizedBox(height: 40),

                  // --- Input Form Card ---
                  Container(
                    padding: const EdgeInsets.all(24.0),
                    decoration: BoxDecoration(
                      color: cardColor, 
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(color: accentColor.withOpacity(0.2), width: 1), // Subtle gold border
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withOpacity(0.05), // Faint gold glow
                          blurRadius: 30, 
                          offset: const Offset(0, 10)
                        )
                      ],
                    ),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          
                          // Name Field
                          if (!_isLogin) ...[
                            TextField(
                              controller: _nameController,
                              style: const TextStyle(color: Colors.white), 
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: 'Display Name',
                                labelStyle: const TextStyle(color: Colors.white54), 
                                prefixIcon: Icon(Icons.person_outline, color: accentColor),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white12)),
                                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accentColor, width: 2)),
                                filled: true,
                                fillColor: inputFillColor, 
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Email Field
                          TextField(
                            controller: _emailController,
                            style: const TextStyle(color: Colors.white), 
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Email Address',
                              labelStyle: const TextStyle(color: Colors.white54), 
                              prefixIcon: Icon(Icons.email_outlined, color: accentColor),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white12)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accentColor, width: 2)),
                              filled: true,
                              fillColor: inputFillColor,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Password Field
                          TextField(
                            controller: _passwordController,
                            style: const TextStyle(color: Colors.white), 
                            obscureText: !_isPasswordVisible,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(), 
                            decoration: InputDecoration(
                              labelText: 'Password',
                              labelStyle: const TextStyle(color: Colors.white54), 
                              prefixIcon: Icon(Icons.lock_outline, color: accentColor),
                              suffixIcon: IconButton(
                                icon: Icon(_isPasswordVisible ? Icons.visibility : Icons.visibility_off, color: Colors.white54), 
                                onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                              ),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white12)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accentColor, width: 2)),
                              filled: true,
                              fillColor: inputFillColor,
                            ),
                          ),
                          
                          // --- FORGOT PASSWORD BUTTON ---
                          if (_isLogin)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _showForgotPasswordDialog,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text('Forgot Password?', style: TextStyle(color: accentColor, fontWeight: FontWeight.bold)), 
                              ),
                            )
                          else
                            const SizedBox(height: 24), 

                          // Error Message Box
                          if (_errorMessage.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.redAccent.withOpacity(0.5))),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(_errorMessage, style: const TextStyle(color: Colors.redAccent, fontSize: 14, fontWeight: FontWeight.bold))),
                                ],
                              ),
                            ),
                          ],

                          // Submit Button 
                          ElevatedButton(
                            onPressed: _isLoading ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: accentColor, 
                              foregroundColor: Colors.black, // Sharp contrast: Black text on Gold
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              elevation: 5,
                              shadowColor: accentColor.withOpacity(0.4),
                            ),
                            child: _isLoading
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 3, valueColor: AlwaysStoppedAnimation<Color>(Colors.black)))
                                : Text(_isLogin ? 'Log In' : 'Create Account', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // --- Toggle Login/Register ---
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isLogin = !_isLogin;
                        _errorMessage = ''; 
                      });
                    },
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: RichText(
                      text: TextSpan(
                        text: _isLogin ? "Don't have an account? " : "Already have an account? ",
                        style: const TextStyle(color: Colors.white70, fontSize: 16), 
                        children: [
                          const TextSpan(text: '  '), 
                          TextSpan(
                            text: _isLogin ? 'Sign Up' : 'Log In', 
                            style: TextStyle(color: accentColor, fontWeight: FontWeight.bold, letterSpacing: 1),
                          ), 
                        ],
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