import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../aadhaar/services/aadhaar_api_service.dart';
import '../data/mock_data.dart';
import '../services/esic_api_service.dart';
import '../services/facerd_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/esic_primary_button.dart';
import 'dependent_list_screen.dart';

class LoginScreen extends StatefulWidget {
  final EsicApiService? apiService;
  final AadhaarApiService? aadhaarApiService;
  final FaceRDService? faceRDService;

  const LoginScreen({
    super.key,
    this.apiService,
    this.aadhaarApiService,
    this.faceRDService,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _ipController = TextEditingController();
  late final EsicApiService _apiService;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? EsicApiService();
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _handleGetDetails() async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();
    final ipNumber = _ipController.text.trim();

    if (ipNumber.isEmpty) {
      AppToast.show(
        context,
        message: 'Please enter IP Number',
        type: AppToastType.error,
      );
      return;
    }

    if (ipNumber.length < 6) {
      AppToast.show(
        context,
        message: 'Please enter a valid IP Number (min 6 digits)',
        type: AppToastType.error,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final dependents = await _apiService.fetchLiveListDetails(ipNumber);
      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'dependent_list'),
          builder: (_) => DependentListScreen(
            ipNumber: ipNumber,
            location: EsicMockData.staticLocation,
            dependents: dependents,
            apiService: _apiService,
            aadhaarApiService: widget.aadhaarApiService,
            faceRDService: widget.faceRDService,
          ),
        ),
      );
    } on EsicApiException catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Unable to fetch details',
        subtitle: e.message,
        type: AppToastType.error,
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Something went wrong',
        subtitle: e.toString(),
        type: AppToastType.error,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EsicColors.scaffoldBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
          child: Column(
            children: [
              // ESIC Logo (centered at top)
              Center(
                child: Image.asset(
                  'assets/images/esic_logo.png',
                  width: 118,
                  height: 118,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 18),

              // Welcome Heading
              const Text(
                'Welcome to the',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: EsicColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'ESIC Hospital, Basaidarapur, DL',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: EsicColors.primaryMaroon,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 24),

              // Main Form Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                decoration: BoxDecoration(
                  color: EsicColors.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Enter IP Number
                    const Text(
                      'Enter IP Number',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: EsicColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _ipController,
                      enabled: !_isLoading,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _handleGetDetails(),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: EsicColors.textDark,
                        letterSpacing: 0.4,
                      ),
                      decoration: InputDecoration(
                        hintText: 'IP Number',
                        hintStyle: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFFBDBDBD),
                        ),
                        filled: true,
                        fillColor: EsicColors.inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: EsicColors.primaryMaroon,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // CTA Button: Get the Details
                    EsicPrimaryButton(
                      label: 'Get the Details',
                      isLoading: _isLoading,
                      onPressed: _handleGetDetails,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
