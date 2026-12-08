import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import 'tables_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _serverController = TextEditingController(
    text: '',
  );
  final _passwordFocusNode = FocusNode();
  final _usernameFocusNode = FocusNode();
  bool _showServerField = false;
  String? _statusMessage;
  bool _isError = false;
  List<String> _usernames = [];

  late final AnimationController _titleAnim;
  late final AnimationController _phoneAnim;
  late final Animation<double> _titleFade;
  late final Animation<double> _titleY;
  late final Animation<double> _phoneFade;
  late final Animation<double> _phoneY;

  @override
  void initState() {
    super.initState();
    // Title: fade + translate fixed pixels (layout never shifts, text never reflows)
    _titleAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _titleFade = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _titleAnim, curve: Curves.easeOut));
    _titleY = Tween<double>(begin: -30, end: 0)
        .animate(CurvedAnimation(parent: _titleAnim, curve: Curves.easeOutCubic));

    // Phone: fade + bounce up fixed pixels
    _phoneAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 750));
    _phoneFade = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _phoneAnim, curve: Curves.easeOut));
    _phoneY = Tween<double>(begin: 30, end: 0)
        .animate(CurvedAnimation(parent: _phoneAnim, curve: Curves.easeOutBack));

    // Start animations after first frame so they are always visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Auto-detect and apply server URL
      final provider = context.read<AppProvider>();
      if (_serverController.text.isEmpty) {
        _serverController.text = provider.api.baseUrl;
      }
      _loadUsernames();
      _prefillSavedCredentials();
      _titleAnim.forward();
      Future.delayed(const Duration(milliseconds: 400),
          () { if (mounted) _phoneAnim.forward(); });
    });
  }

  Future<void> _prefillSavedCredentials() async {
    final creds = await AppProvider.loadSavedCredentials();
    if (creds != null && mounted) {
      _usernameController.text = creds['username']!;
      _passwordController.text = creds['password']!;
    }
  }

  Future<void> _loadUsernames() async {
    try {
      final api = context.read<AppProvider>().api;
      final names = await api.getUsernames();
      // Hide management user from dropdown
      names.removeWhere((n) => n.toLowerCase() == 'rawa');
      if (mounted) setState(() => _usernames = names);
    } catch (e) {
      if (mounted) {
        String msg;
        if (e is DioException &&
            (e.type == DioExceptionType.connectionTimeout ||
             e.type == DioExceptionType.receiveTimeout ||
             e.type == DioExceptionType.connectionError)) {
          msg = '🔌  سێرڤەر بەردەست نییە!\n\n'
              'دڵنیابە:\n'
              '• کومپیوتەری سێرڤەر کارئەکات\n'
              '• هەر دوو ئامێر بە هەمان WiFi پەیوەندن\n'
              '• IP ناونیشانەکە دروستە';
        } else {
          msg = 'ناتوانرێ بەکارهێنەرەکان بارکرێن.\nپەیوەندی سێرڤەر بپشکنە.';
        }
        setState(() {
          _statusMessage = msg;
          _isError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _titleAnim.dispose();
    _phoneAnim.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _serverController.dispose();
    _passwordFocusNode.dispose();
    _usernameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final provider = context.read<AppProvider>();

    if (_serverController.text.trim().isNotEmpty) {
      final newUrl = _serverController.text.trim();
      provider.updateServerUrl(newUrl);
      await ApiService.saveUrl(newUrl);
    }

    setState(() => _statusMessage = null);

    final success = await provider.login(
      _usernameController.text.trim(),
      _passwordController.text.trim(),
    );

    if (success && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const TablesScreen()),
      );
    } else if (mounted) {
      setState(() {
        _statusMessage =
            provider.error ?? 'ناوی بەکارهێنەر یان وشەی نهێنی هەڵەیە';
        _isError = true;
      });
      provider.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final ts = GoogleFonts.notoKufiArabic();
    final size = MediaQuery.of(context).size;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
            ),
          ),
          child: Stack(
            children: [
              _buildDecorativeElements(size),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 750;
                  final formPaddingH = isWide ? 50.0 : 24.0;
                  return isWide
                    ? Row(
                        children: [
                          SizedBox(
                            width: 460,
                            child: Center(child: _buildFoodIllustration()),
                          ),
                          Expanded(
                            child: Center(
                              child: SingleChildScrollView(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 30, vertical: 20),
                                  padding: EdgeInsets.fromLTRB(formPaddingH, 20, formPaddingH, 50),
                                  decoration: _formDecoration(),
                                  child: _buildLoginForm(context, ts, provider),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: SingleChildScrollView(
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 20),
                            padding: EdgeInsets.fromLTRB(formPaddingH, 20, formPaddingH, 40),
                            decoration: _formDecoration(),
                            child: _buildLoginForm(context, ts, provider),
                          ),
                        ),
                      );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _formDecoration() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFFFF), Color(0xFFF8F9FA)],
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.15),
          blurRadius: 30,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  Widget _buildLoginForm(BuildContext context, TextStyle ts, AppProvider provider) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _titleAnim,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, _titleY.value),
            child: Opacity(opacity: _titleFade.value, child: child),
          ),
          child: Column(
            children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF11998e).withValues(alpha: 0.2),
                      blurRadius: 10, spreadRadius: 1, offset: const Offset(0, 4)),
                  ],
                ),
                child: const Icon(Icons.restaurant_menu_rounded, color: Colors.white, size: 40),
              ),
              const SizedBox(height: 24),
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFFE53935), Color(0xFF5A5A5A)],
                ).createShader(bounds),
                child: Text('سیستەمی ڕیستۆرانت و شیرینی',
                  style: ts.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white, height: 1.3),
                  textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AnimatedBuilder(
          animation: _phoneAnim,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, _phoneY.value),
            child: Opacity(opacity: _phoneFade.value, child: child),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4EB),
              borderRadius: BorderRadius.circular(50),
              border: Border.all(color: const Color(0xFFf7971e).withValues(alpha: 0.6), width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFFf7971e), Color(0xFFff6b35)]),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 14),
                ),
                const SizedBox(width: 8),
                Text('07701599538', style: ts.copyWith(
                  fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFF7A3500), letterSpacing: 1.5)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
        Align(
          alignment: Alignment.centerRight,
          child: Text('ناوی بەکارهێنەر', style: ts.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: const Color(0xFF4A5568))),
        ),
        const SizedBox(height: 8),
        Stack(children: [
          LayoutBuilder(builder: (context, constraints) {
            return DropdownMenu<String>(
              controller: _usernameController, width: constraints.maxWidth,
              enableFilter: true, requestFocusOnTap: true, focusNode: _usernameFocusNode,
              textStyle: ts.copyWith(fontSize: 15),
              inputDecorationTheme: InputDecorationTheme(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 2)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 2)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF11998e), width: 2)),
                contentPadding: const EdgeInsets.only(left: 16, right: 45, top: 14, bottom: 14),
                filled: true, fillColor: Colors.white,
              ),
              menuStyle: MenuStyle(
                backgroundColor: WidgetStatePropertyAll(Colors.white),
                shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE1E5E9)))),
                elevation: const WidgetStatePropertyAll(4),
              ),
              onSelected: (String? value) { if (value != null) { _usernameController.text = value; _passwordController.clear(); _passwordFocusNode.requestFocus(); } },
              dropdownMenuEntries: _usernames.map((name) => DropdownMenuEntry<String>(value: name, label: name, style: MenuItemButton.styleFrom(textStyle: ts.copyWith(fontSize: 14)))).toList(),
            );
          }),
          Positioned(right: 15, top: 0, bottom: 0, child: IgnorePointer(child: Center(child: Icon(Icons.person_rounded, color: Color(0xFF11998e), size: 22)))),
        ]),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: Text('وشەی نهێنی', style: ts.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: const Color(0xFF4A5568))),
        ),
        const SizedBox(height: 8),
        Stack(children: [
          TextField(controller: _passwordController, focusNode: _passwordFocusNode, obscureText: true,
            style: ts.copyWith(fontSize: 15), decoration: _buildInputDecoration(), textInputAction: TextInputAction.done, onSubmitted: (_) => _login()),
          Positioned(right: 15, top: 0, bottom: 0, child: IgnorePointer(child: Center(child: Text('🔒', style: TextStyle(fontSize: 16))))),
        ]),
        const SizedBox(height: 16),
        if (provider.isLoading)
          const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: SizedBox(width: 36, height: 36, child: CircularProgressIndicator(color: Color(0xFF11998e), strokeWidth: 3))),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, height: 50,
          child: ElevatedButton(
            onPressed: provider.isLoading ? null : _login,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF11998e), foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
            child: Text('چوونەژوورەوە', style: ts.copyWith(fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 20),
        GestureDetector(onTap: () => _showForgotPasswordDialog(ts),
          child: Text('وشەی نهێنیت لەبیر کردووە؟', style: ts.copyWith(fontSize: 13, color: const Color(0xFF11998e)))),
        if (_statusMessage != null) ...[
          const SizedBox(height: 16),
          Container(width: double.infinity, padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _isError ? const Color(0xFFFEE2E2) : const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(8)),
            child: Text(_statusMessage!, style: ts.copyWith(fontSize: 13, color: _isError ? const Color(0xFFDC2626) : const Color(0xFF059669)), textAlign: TextAlign.center)),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => setState(() => _showServerField = !_showServerField),
          icon: Icon(_showServerField ? Icons.expand_less : Icons.settings, size: 16, color: const Color(0xFF718096)),
          label: Text('ڕێکخستنی سێرڤەر', style: ts.copyWith(color: const Color(0xFF718096), fontSize: 12)),
        ),
        if (_showServerField) ...[
          const SizedBox(height: 8),
          TextField(controller: _serverController, style: ts.copyWith(fontSize: 13), textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: 'Server URL', labelStyle: ts.copyWith(fontSize: 12),
              prefixIcon: const Icon(Icons.dns_outlined, size: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              hintText: 'http://192.168.1.x:5000', hintStyle: const TextStyle(fontSize: 12))),
        ],
      ],
    );
  }

  // Forgot password dialog (matching WPF frm_forget)
  void _showForgotPasswordDialog(TextStyle ts) {
    final api = context.read<AppProvider>().api;
    final answerCtrl = TextEditingController();
    List<Map<String, dynamic>> questions = [];
    int? selectedQuestionId;
    String? selectedUsername = _usernameController.text.trim().isNotEmpty
        ? _usernameController.text.trim()
        : null;
    String? recoveredPassword;
    String? errorMsg;
    bool questionsLoaded = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          // Load all security questions once
          if (!questionsLoaded) {
            questionsLoaded = true;
            api.getAllSecurityQuestions().then((q) {
              setDialogState(() => questions = q);
            }).catchError((_) {});
          }
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25)),
              child: Container(
                width: 500,
                constraints: const BoxConstraints(maxHeight: 650),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Title bar (purple gradient like WPF)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
                        ),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(25),
                          topRight: Radius.circular(25),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('لەبیرکردنی وشەی نهێنی',
                                style: ts.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white),
                                textAlign: TextAlign.center),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(ctx).pop(),
                            child: const Text('✕',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16)),
                          ),
                        ],
                      ),
                    ),

                    // Content
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(25),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header icon
                            Center(
                              child: Container(
                                width: 60,
                                height: 60,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFF11998e),
                                      Color(0xFF38ef7d)
                                    ],
                                  ),
                                ),
                                child: const Center(
                                    child: Text('🔐',
                                        style: TextStyle(fontSize: 26))),
                              ),
                            ),
                            const SizedBox(height: 15),
                            Center(
                              child: Text('گەڕانەوەی وشەی نهێنی',
                                  style: ts.copyWith(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(height: 20),

                            // Step 1: Username
                            Text('۱. ناوی بەکارهێنەر',
                                style: ts.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF555555))),
                            const SizedBox(height: 4),
                            Stack(
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    return DropdownMenu<String>(
                                      width: constraints.maxWidth,
                                      initialSelection: selectedUsername,
                                      textStyle: ts.copyWith(fontSize: 14),
                                      textAlign: TextAlign.right,
                                      inputDecorationTheme: _dialogDropdownTheme(),
                                      menuStyle: _dialogMenuStyle(),
                                      onSelected: (val) {
                                        setDialogState(() {
                                          selectedUsername = val;
                                          recoveredPassword = null;
                                          errorMsg = null;
                                        });
                                      },
                                      dropdownMenuEntries:
                                          _usernames.map((name) {
                                        return DropdownMenuEntry<String>(
                                          value: name,
                                          label: name,
                                          style: MenuItemButton.styleFrom(
                                            textStyle: ts.copyWith(fontSize: 14),
                                          ),
                                        );
                                      }).toList(),
                                    );
                                  },
                                ),
                                Positioned(
                                  right: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Text('👤',
                                          style: TextStyle(fontSize: 16)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 15),

                            // Step 2: Security question
                            Text('۲. پرسیاری ئاسایشی',
                                style: ts.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF555555))),
                            const SizedBox(height: 4),
                            Stack(
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    return DropdownMenu<int>(
                                      width: constraints.maxWidth,
                                      textStyle: ts.copyWith(fontSize: 14),
                                      textAlign: TextAlign.right,
                                      inputDecorationTheme: _dialogDropdownTheme(),
                                      menuStyle: _dialogMenuStyle(),
                                      onSelected: (val) {
                                        setDialogState(() {
                                          selectedQuestionId = val;
                                          recoveredPassword = null;
                                          errorMsg = null;
                                        });
                                      },
                                      dropdownMenuEntries:
                                          questions.map((q) {
                                        final id = q['QuestionID'] ??
                                            q['questionID'] ??
                                            q['questionId'];
                                        final text = q['QuestionText'] ??
                                            q['questionText'] ??
                                            '';
                                        return DropdownMenuEntry<int>(
                                          value: id,
                                          label: text,
                                          style: MenuItemButton.styleFrom(
                                            textStyle: ts.copyWith(fontSize: 14),
                                          ),
                                        );
                                      }).toList(),
                                    );
                                  },
                                ),
                                Positioned(
                                  right: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Text('❓',
                                          style: TextStyle(fontSize: 16)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 15),

                            // Step 3: Answer
                            Text('۳. وەڵامی پرسیارەکە',
                                style: ts.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF555555))),
                            const SizedBox(height: 4),
                            Stack(
                              children: [
                                TextField(
                                  controller: answerCtrl,
                                  style: ts.copyWith(fontSize: 14),
                                  decoration: _buildDialogInput(
                                    hintText: 'وەڵامی دروست بنوسە',
                                  ),
                                  autocorrect: false,
                                  enableSuggestions: false,
                                ),
                                Positioned(
                                  right: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Text('✏️',
                                          style: TextStyle(fontSize: 14)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 15),

                            // Step 4: Password result
                            Text('۴. وشەی نهێنی',
                                style: ts.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF555555))),
                            const SizedBox(height: 4),
                            Stack(
                              children: [
                                Container(
                                  height: 50,
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(
                                      left: 16, right: 40),
                                  decoration: BoxDecoration(
                                    color: recoveredPassword != null
                                        ? const Color(0xFFDCFCE7)
                                        : const Color(0xFFF8F9FA),
                                    border: Border.all(
                                        color: recoveredPassword != null
                                            ? const Color(0xFF10B981)
                                            : const Color(0xFFCCCCCC),
                                        width: 2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    recoveredPassword ??
                                        'پێشتر پشتڕاستکردنەوە ئەنجام بدە',
                                    style: ts.copyWith(
                                      fontSize: 14,
                                      fontWeight: recoveredPassword != null
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: recoveredPassword != null
                                          ? const Color(0xFF059669)
                                          : const Color(0xFF9CA3AF),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Text('🔑',
                                          style: TextStyle(fontSize: 14)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 15),

                            // Error message
                            if (errorMsg != null)
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: const Color(0xFFFF5757)
                                          .withValues(alpha: 0.3)),
                                ),
                                child: Text(errorMsg!,
                                    style: ts.copyWith(
                                        fontSize: 13,
                                        color: const Color(0xFFE74C3C)),
                                    textAlign: TextAlign.center),
                              ),

                            const SizedBox(height: 20),

                            // Buttons
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Verify button
                                ElevatedButton(
                                  onPressed: () async {
                                    if (selectedUsername == null ||
                                        selectedQuestionId == null ||
                                        answerCtrl.text.trim().isEmpty) {
                                      setDialogState(() => errorMsg =
                                          'تکایە هەموو خانەکان پڕبکەوە');
                                      return;
                                    }
                                    try {
                                      final result =
                                          await api.verifySecurity(
                                        selectedUsername!,
                                        selectedQuestionId!,
                                        answerCtrl.text.trim(),
                                      );
                                      if (result['success'] == true) {
                                        setDialogState(() {
                                          recoveredPassword =
                                              result['password'] ?? '';
                                          errorMsg = null;
                                        });
                                      } else {
                                        setDialogState(() {
                                          errorMsg = 'وەڵامەکە هەڵەیە';
                                          recoveredPassword = null;
                                        });
                                      }
                                    } catch (e) {
                                      setDialogState(
                                          () => errorMsg = 'هەڵە: $e');
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF11998e),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 30, vertical: 14),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(25)),
                                  ),
                                  child: Text('پشتڕاستکردنەوە',
                                      style: ts.copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600)),
                                ),
                                const SizedBox(width: 15),
                                // Reset button
                                ElevatedButton(
                                  onPressed: () {
                                    setDialogState(() {
                                      answerCtrl.clear();
                                      selectedUsername = null;
                                      selectedQuestionId = null;
                                      recoveredPassword = null;
                                      errorMsg = null;
                                    });
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFE74C3C),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 30, vertical: 14),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(25)),
                                  ),
                                  child: Text('ڕیسێتکردن',
                                      style: ts.copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),

                            // Copy password button (shown after success)
                            if (recoveredPassword != null) ...[
                              const SizedBox(height: 15),
                              Center(
                                child: ElevatedButton(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: recoveredPassword!));
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF10B981),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 30, vertical: 14),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(25)),
                                  ),
                                  child: Text('کۆپیکردنی وشەی نهێنی',
                                      style: ts.copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  InputDecoration _buildInputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.only(left: 16, right: 45, top: 16, bottom: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE1E5E9), width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE1E5E9), width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF11998e), width: 2),
      ),
    );
  }

  InputDecorationTheme _dialogDropdownTheme() {
    return InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF11998e), width: 2),
      ),
      contentPadding:
          const EdgeInsets.only(left: 16, right: 40, top: 14, bottom: 14),
      filled: true,
      fillColor: Colors.white,
    );
  }

  MenuStyle _dialogMenuStyle() {
    return MenuStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.white),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE1E5E9)),
        ),
      ),
      elevation: const WidgetStatePropertyAll(4),
    );
  }

  InputDecoration _buildDialogInput({String? hintText}) {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
      contentPadding: const EdgeInsets.only(left: 16, right: 40, top: 14, bottom: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF11998e), width: 2),
      ),
    );
  }

  Widget _buildDecorativeElements(Size size) {
    return Stack(
      children: [
        Positioned(
          top: 0, left: 0, right: 0,
          child: CustomPaint(
              size: Size(size.width, 120),
              painter: _CurvePainter(isTop: true)),
        ),
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: CustomPaint(
              size: Size(size.width, 120),
              painter: _CurvePainter(isTop: false)),
        ),
        Positioned(
          left: size.width * 0.7, top: size.height * 0.15,
          child: Container(width: 100, height: 100,
              decoration: BoxDecoration(shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05))),
        ),
        Positioned(
          left: size.width * 0.1, bottom: size.height * 0.15,
          child: Container(width: 60, height: 60,
              decoration: BoxDecoration(shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08))),
        ),
      ],
    );
  }

  Widget _buildFoodIllustration() {
    return SizedBox(
      width: 380, height: 380,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(width: 320, height: 320,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(center: const Alignment(-0.2, -0.2),
                colors: [const Color(0xFF11998e).withValues(alpha: 0.3),
                  const Color(0xFF11998e).withValues(alpha: 0.0)],
                stops: const [0.7, 1.0]))),
          Container(width: 300, height: 300,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: const RadialGradient(center: Alignment(-0.3, -0.3),
                colors: [Colors.white, Color(0xFFE0F5EE), Color(0xFFC0EAD8)],
                stops: [0.0, 0.5, 1.0]),
              boxShadow: [BoxShadow(color: const Color(0xFF4A5568).withValues(alpha: 0.35),
                  blurRadius: 40, offset: const Offset(-10, 15))])),
          Container(width: 210, height: 210,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: const RadialGradient(center: Alignment(-0.2, -0.2),
                colors: [Color(0xFFD0F0E4), Color(0xFFB0DFD0)]),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 15, offset: const Offset(-3, 8))])),
          Container(width: 170, height: 170,
            decoration: const BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(center: Alignment(-0.3, -0.3),
                colors: [Colors.white, Color(0xFFEAF7F1), Color(0xFFD0EEE3)],
                stops: [0.0, 0.6, 1.0]))),
          Container(width: 90, height: 90,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: const RadialGradient(center: Alignment(-0.2, -0.2),
                colors: [Color(0xFF56C596), Color(0xFF11998e), Color(0xFF0d7a65)]),
              boxShadow: [BoxShadow(color: const Color(0xFF11998e).withValues(alpha: 0.4),
                  blurRadius: 15, offset: const Offset(0, 5))]),
            child: const Icon(Icons.restaurant_menu, color: Colors.white, size: 45)),
          Positioned(left: 45, top: 100,
            child: Transform.rotate(angle: -0.3,
              child: Icon(Icons.restaurant, size: 60,
                  color: const Color(0xFF11998e).withValues(alpha: 0.6)))),
          ..._buildSpheres(),
        ],
      ),
    );
  }

  List<Widget> _buildSpheres() {
    final spheres = [
      {'right': 80.0, 'top': 25.0, 'size': 20.0, 'colors': [0xFF81e8b0, 0xFF11998e, 0xFF0d7a65]},
      {'left': 80.0, 'top': 55.0, 'size': 14.0, 'colors': [0xFF38ef7d, 0xFF38ef7d, 0xFF0d7a65]},
      {'right': 75.0, 'bottom': 35.0, 'size': 16.0, 'colors': [0xFF81e8b0, 0xFF11998e, 0xFF0d7a65]},
      {'left': 100.0, 'bottom': 60.0, 'size': 10.0, 'colors': [0xFF38ef7d, 0xFF38ef7d, 0xFF0d7a65]},
    ];
    return spheres.map((s) {
      final size = s['size'] as double;
      final colors = (s['colors'] as List<int>).map((c) => Color(c)).toList();
      return Positioned(
        right: s['right'] as double?,
        left: s['left'] as double?,
        top: s['top'] as double?,
        bottom: s['bottom'] as double?,
        child: Container(width: size, height: size,
          decoration: BoxDecoration(shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(-0.3, -0.3), colors: colors),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3),
                blurRadius: size / 4, offset: const Offset(0, 2))])),
      );
    }).toList();
  }
}

class _CurvePainter extends CustomPainter {
  final bool isTop;
  _CurvePainter({required this.isTop});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;
    final path = Path();
    if (isTop) {
      path.moveTo(0, 0);
      path.quadraticBezierTo(size.width * 0.25, 80, size.width * 0.5, 60);
      path.quadraticBezierTo(size.width * 0.75, 40, size.width, 40);
      path.lineTo(size.width, 0);
      path.close();
    } else {
      path.moveTo(0, size.height);
      path.quadraticBezierTo(size.width * 0.25, size.height - 80, size.width * 0.5, size.height - 60);
      path.quadraticBezierTo(size.width * 0.75, size.height - 40, size.width, size.height - 40);
      path.lineTo(size.width, size.height);
      path.close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
