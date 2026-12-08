import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import 'login_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _ipController = TextEditingController();
  bool _isTesting = false;
  String? _errorMsg;
  String? _successMsg;

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _testAndSave() async {
    final ip = _ipController.text.trim();
    if (ip.isEmpty) {
      setState(() => _errorMsg = 'تکایە ئای‌پی PC ئەکەرە بنووسە');
      return;
    }

    // Auto-add http:// and default port if missing
    String url;
    if (ip.startsWith('http')) {
      url = ip; // already full URL
    } else if (ip.contains(':')) {
      url = 'http://$ip'; // has port already e.g. "192.168.1.2:5000"
    } else {
      url = 'http://$ip:5000'; // just IP/hostname, add default port
    }

    setState(() {
      _isTesting = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      // Test connection to health endpoint
      final testApi = ApiService(url);
      await testApi.getUsernames();

      // Save URL persistently
      await ApiService.saveUrl(url);

      // Update provider
      if (mounted) {
        context.read<AppProvider>().updateServerUrl(url);
        setState(() {
          _isTesting = false;
          _successMsg = 'پەیوەندی سەرکەوتوو بوو!';
        });

        await Future.delayed(const Duration(milliseconds: 800));

        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isTesting = false;
          _errorMsg = 'پەیوەندی نەبوو — دڵنیابە API لە PC دەکەیتەوە و ئای‌پی دروستە';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ts = GoogleFonts.notoKufiArabic();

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
          child: Center(
            child: SingleChildScrollView(
              child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Icon
                  Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
                      ),
                    ),
                    child: const Icon(Icons.settings_ethernet_rounded,
                        color: Colors.white, size: 40),
                  ),
                  const SizedBox(height: 20),

                  // Title
                  Text('دانانی سیستەم',
                      style: ts.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1A202C))),
                  const SizedBox(height: 8),
                  Text('تەنها یەک جار پێویستە',
                      style: ts.copyWith(
                          fontSize: 13,
                          color: const Color(0xFF718096))),
                  const SizedBox(height: 32),

                  // Instructions box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F7F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF11998e).withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('چۆن ئای‌پی PC بزانم؟',
                            style: ts.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF11998e))),
                        const SizedBox(height: 8),
                        Text('١. لە PC بچۆ Start Menu',
                            style: ts.copyWith(fontSize: 12, color: const Color(0xFF4A5568))),
                        Text('٢. بنووسە: cmd',
                            style: ts.copyWith(fontSize: 12, color: const Color(0xFF4A5568))),
                        Text('٣. بنووسە: ipconfig',
                            style: ts.copyWith(fontSize: 12, color: const Color(0xFF4A5568))),
                        Text('٤. ژمارەی IPv4 Address بنووسە ئێرە',
                            style: ts.copyWith(fontSize: 12, color: const Color(0xFF4A5568))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // IP Input
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text('ئای‌پی PC',
                        style: ts.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF4A5568))),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ipController,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.url,
                    style: ts.copyWith(fontSize: 16),
                    decoration: InputDecoration(
                      hintText: '192.168.1.x',
                      hintStyle: const TextStyle(color: Color(0xFFBBBBBB)),
                      filled: true,
                      fillColor: const Color(0xFFF8F9FA),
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
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      prefixIcon: const Icon(Icons.computer_rounded,
                          color: Color(0xFF11998e)),
                    ),
                    onSubmitted: (_) => _testAndSave(),
                  ),
                  const SizedBox(height: 20),

                  // Error / Success message
                  if (_errorMsg != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_errorMsg!,
                          style: ts.copyWith(
                              fontSize: 13, color: const Color(0xFFDC2626)),
                          textAlign: TextAlign.center),
                    ),
                  if (_successMsg != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_successMsg!,
                          style: ts.copyWith(
                              fontSize: 13, color: const Color(0xFF059669)),
                          textAlign: TextAlign.center),
                    ),
                  const SizedBox(height: 20),

                  // Connect button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isTesting ? null : _testAndSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF11998e),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: _isTesting
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 3))
                          : Text('پەیوەندی و پێشدەچین',
                              style: ts.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                    ),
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
