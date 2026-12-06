import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import '../services/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/custom_dropdown.dart';
import '../widgets/app_brand_background.dart';
import '../widgets/app_decor.dart';
import '../services/payment_gate.dart';
import 'dashboard_screen.dart';


// Country list for the mobile field (flag, name, ISO code, dial code). Auto-selected from the phone's region.
class _Country {
  final String flag, name, iso, dial;
  const _Country(this.flag, this.name, this.iso, this.dial);
}

const List<_Country> _countries = [
  _Country('🇮🇳', 'India', 'IN', '91'),
  _Country('🇦🇪', 'United Arab Emirates', 'AE', '971'),
  _Country('🇺🇸', 'United States', 'US', '1'),
  _Country('🇨🇦', 'Canada', 'CA', '1'),
  _Country('🇬🇧', 'United Kingdom', 'GB', '44'),
  _Country('🇳🇵', 'Nepal', 'NP', '977'),
  _Country('🇧🇩', 'Bangladesh', 'BD', '880'),
  _Country('🇵🇰', 'Pakistan', 'PK', '92'),
  _Country('🇱🇰', 'Sri Lanka', 'LK', '94'),
  _Country('🇸🇦', 'Saudi Arabia', 'SA', '966'),
  _Country('🇶🇦', 'Qatar', 'QA', '974'),
  _Country('🇰🇼', 'Kuwait', 'KW', '965'),
  _Country('🇴🇲', 'Oman', 'OM', '968'),
  _Country('🇧🇭', 'Bahrain', 'BH', '973'),
  _Country('🇦🇺', 'Australia', 'AU', '61'),
  _Country('🇳🇿', 'New Zealand', 'NZ', '64'),
  _Country('🇸🇬', 'Singapore', 'SG', '65'),
  _Country('🇲🇾', 'Malaysia', 'MY', '60'),
  _Country('🇮🇩', 'Indonesia', 'ID', '62'),
  _Country('🇵🇭', 'Philippines', 'PH', '63'),
  _Country('🇹🇭', 'Thailand', 'TH', '66'),
  _Country('🇻🇳', 'Vietnam', 'VN', '84'),
  _Country('🇯🇵', 'Japan', 'JP', '81'),
  _Country('🇰🇷', 'South Korea', 'KR', '82'),
  _Country('🇨🇳', 'China', 'CN', '86'),
  _Country('🇩🇪', 'Germany', 'DE', '49'),
  _Country('🇫🇷', 'France', 'FR', '33'),
  _Country('🇮🇹', 'Italy', 'IT', '39'),
  _Country('🇪🇸', 'Spain', 'ES', '34'),
  _Country('🇳🇱', 'Netherlands', 'NL', '31'),
  _Country('🇮🇪', 'Ireland', 'IE', '353'),
  _Country('🇷🇺', 'Russia', 'RU', '7'),
  _Country('🇹🇷', 'Turkey', 'TR', '90'),
  _Country('🇪🇬', 'Egypt', 'EG', '20'),
  _Country('🇿🇦', 'South Africa', 'ZA', '27'),
  _Country('🇳🇬', 'Nigeria', 'NG', '234'),
  _Country('🇰🇪', 'Kenya', 'KE', '254'),
  _Country('🇧🇷', 'Brazil', 'BR', '55'),
  _Country('🇲🇽', 'Mexico', 'MX', '52'),
  _Country('🇦🇫', 'Afghanistan', 'AF', '93'),
  _Country('🇲🇻', 'Maldives', 'MV', '960'),
  _Country('🇧🇹', 'Bhutan', 'BT', '975'),
  _Country('🇲🇲', 'Myanmar', 'MM', '95'),
];

bool _looksFake(String d) {
  if (RegExp(r'^(\d)\1{5,}$').hasMatch(d)) return true; // 9999999999
  if (RegExp(r'^(\d{2})\1{2,}\d?$').hasMatch(d)) return true; // 1212121212
  if (RegExp(r'^(\d{3})\1{2,}\d?$').hasMatch(d)) return true; // 123123123
  // 8 digits in a straight run anywhere (12345678 / 98765432) never happens in a real number
  const asc = '01234567890123456789';
  const desc = '98765432109876543210';
  for (var i = 0; i + 8 <= d.length; i++) {
    final w = d.substring(i, i + 8);
    if (asc.contains(w) || desc.contains(w)) return true;
  }
  return false;
}

/// Returns the number as "+<code><number>" or null (with [error] set) when it does not look valid.
/// Same rules as the backend (routes/auth.js) - the backend is the final check.
String? _checkMobile(_Country c, String typed, void Function(String) error) {
  var digits = typed.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) {
    error('Mobile number is required');
    return null;
  }
  digits = digits.replaceFirst(RegExp(r'^0+'), ''); // trunk prefix (0...)
  if (c.dial == '91' && digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
  if (c.dial == '91') {
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
      error('Enter a valid 10-digit Indian number (starts with 6, 7, 8 or 9)');
      return null;
    }
  } else {
    final total = c.dial.length + digits.length;
    if (digits.length < 6 || total < 8 || total > 15) {
      error('Enter a valid mobile number for ${c.name}');
      return null;
    }
  }
  if (_looksFake(digits.length > 8 ? digits.substring(digits.length - 8) : digits) || _looksFake(digits)) {
    error('This number does not look real - please enter your correct number');
    return null;
  }
  return '+${c.dial}$digits';
}

class UsernameSetupScreen extends StatefulWidget {
  const UsernameSetupScreen({super.key});
  @override
  State<UsernameSetupScreen> createState() => _UsernameSetupScreenState();
}

class _UsernameSetupScreenState extends State<UsernameSetupScreen> {
  final _usernameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  bool _isWhatsapp = true; // optional tick - any working number is accepted
  late _Country _country = _detectCountry();
  String _language = 'English';
  bool _loading = false;

  // NOTE: kept as language NAMES (not translated) since this list is sent
  // to the backend as-is and also drives ApiService.setupUsername(language: ...).
  final _languages = const [
    'English',
    'Hindi',
    'Hinglish',
    'Tamil',
    'Bengali',
    'Marathi',
    'Urdu'
  ];

  @override
  void initState() {
    super.initState();
    _prefillSuggestedUsername();
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _mobileCtrl.dispose();
    super.dispose();
  }

  // Auto-detect from the phone's region (no permission needed). Falls back to India.
  _Country _detectCountry() {
    try {
      final locales = WidgetsBinding.instance.platformDispatcher.locales;
      for (final l in locales) {
        final code = (l.countryCode ?? '').toUpperCase();
        if (code.isEmpty) continue;
        for (final c in _countries) {
          if (c.iso == code) return c;
        }
      }
    } catch (_) {}
    return _countries.first;
  }

  Future<void> _openCountrySheet() async {
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<_Country>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) {
        String q = '';
        return StatefulBuilder(builder: (ctx, setSheet) {
          final list = _countries
              .where((c) => c.name.toLowerCase().contains(q) || c.dial.contains(q.replaceAll('+', '')))
              .toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.7,
                child: Column(children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                        color: AppColors.purple.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(4)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      controller: searchCtrl,
                      decoration: const InputDecoration(
                          hintText: 'Search country or code', prefixIcon: Icon(Icons.search, size: 18)),
                      onChanged: (v) => setSheet(() => q = v.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: list
                          .map((c) => ListTile(
                                leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                trailing: Text('+${c.dial}'),
                                onTap: () => Navigator.pop(sheetContext, c),
                              ))
                          .toList(),
                    ),
                  ),
                ]),
              ),
            ),
          );
        });
      },
    );
    if (picked != null && mounted) setState(() => _country = picked);
  }

  void _prefillSuggestedUsername() {
    final user = context.read<AuthProvider>().user ?? {};
    String base = (user['name'] ?? '').toString().trim();
    if (base.isEmpty) {
      final email = (user['email'] ?? '').toString();
      base = email.contains('@') ? email.split('@').first : 'creator';
    }
    base = base.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (base.length < 3) base = 'creator';
    if (base.length > 15) base = base.substring(0, 15);
    final suffix = (DateTime.now().millisecondsSinceEpoch % 900 + 100).toString();
    _usernameCtrl.text = '${base}_$suffix';
  }

  // Language picker opens as a bottom sheet (drag handle + title + tick on the selected item).
  Future<void> _openLanguageSheet() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.purple.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(context.tr('select_language_label'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 8),
                ..._languages.map((lang) => ListTile(
                      title: Text(lang, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: lang == _language ? const Icon(Icons.check_rounded, color: AppColors.purple) : null,
                      onTap: () => Navigator.pop(sheetContext, lang),
                    )),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) {
      setState(() => _language = selected);
    }
  }

  Future<void> _save() async {
    final username = _usernameCtrl.text.trim().replaceFirst('@', '');
    if (username.length < 3) {
      showToast(context, context.tr('username_min_length_error'), isError: true);
      return;
    }
    // Mobile number is COMPULSORY (WhatsApp or any working number) and must look valid.
    var typed = _mobileCtrl.text.trim();
    var country = _country;
    if (typed.startsWith('+')) {
      // user typed/pasted the full number with country code -> pick the matching country
      final only = typed.replaceAll(RegExp(r'[^0-9]'), '');
      final matches = _countries.where((c) => only.startsWith(c.dial)).toList()
        ..sort((a, b) => b.dial.length.compareTo(a.dial.length));
      if (matches.isNotEmpty) {
        country = matches.first;
        typed = only.substring(country.dial.length);
      }
    }
    String? err;
    final mobile = _checkMobile(country, typed, (m) => err = m);
    if (mobile == null) {
      showToast(context, err ?? 'Enter a valid mobile number', isError: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiService.instance.saveMobile(mobile, isWhatsapp: _isWhatsapp);
      await context.read<AuthProvider>().setupUsername(username: username, language: _language);
      if (!mounted) return;
      // Rs1 screen opens FIRST, before the dashboard is ever visible.
      await PaymentGate.instance.showOfferAtSignup(context);
      if (!mounted) return;
      // Rs1 -> Referral -> Connect -> Welcome: ALL of these now come from the Dashboard
      // (the referral popup used to open here, i.e. BEFORE the Rs1 popup).
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const DashboardScreen(freshSignup: true)));
    } catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final avatar = auth.user?['avatar'];

    return Scaffold(
      // Same off-white base + watermark as Splash.
      backgroundColor: const Color(0xFFFAF7FC),
      body: AppBrandBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 30),
                Text(context.tr('setup_profile_title'),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 24),
                Center(
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(gradient: AppColors.gradient, shape: BoxShape.circle),
                    child: avatar != null && avatar.toString().isNotEmpty
                        ? ClipOval(child: Image.network(avatar, fit: BoxFit.cover))
                        : const Center(child: Icon(Icons.person_rounded, color: Colors.white, size: 36)),
                  ),
                ),
                const SizedBox(height: 24),
                Text(context.tr('username_label'),
                    style: TextStyle(color: context.surfaces.textDim, fontSize: 13)),
                const SizedBox(height: 4),
                Text(context.tr('username_suggested_hint'),
                    style: TextStyle(color: context.surfaces.textDim, fontSize: 11.5)),
                const SizedBox(height: 6),
                TextField(
                  controller: _usernameCtrl,
                  decoration: const InputDecoration(
                      hintText: '@tech_creator', prefixIcon: Icon(Icons.alternate_email_rounded, size: 18)),
                ),
                const SizedBox(height: 16),
                Text(context.tr('select_language_label'),
                    style: TextStyle(color: context.surfaces.textDim, fontSize: 13)),
                const SizedBox(height: 6),
                // Bottom-sheet PickerField instead of CustomDropdown.
                PickerField(
                  value: _language,
                  onTap: _openLanguageSheet,
                  prefixIcon: const Icon(Icons.language_rounded, size: 18, color: AppColors.purple),
                ),
                const SizedBox(height: 16),
                Text('Mobile number',
                    style: TextStyle(color: context.surfaces.textDim, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: _mobileCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]'))],
                  maxLength: 18,
                  decoration: InputDecoration(
                    hintText: _country.dial == '91' ? '98765 43210' : 'Mobile number',
                    counterText: '',
                    prefixIcon: InkWell(
                      onTap: _openCountrySheet,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12, right: 6),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(_country.flag, style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 4),
                          Text('+${_country.dial}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          const Icon(Icons.arrow_drop_down_rounded, size: 20),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text('WhatsApp number (any working number is fine)',
                    style: TextStyle(color: context.surfaces.textDim, fontSize: 11.5)),
                const SizedBox(height: 2),
                InkWell(
                  onTap: () => setState(() => _isWhatsapp = !_isWhatsapp),
                  child: Row(children: [
                    Checkbox(
                      value: _isWhatsapp,
                      activeColor: AppColors.purple,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => setState(() => _isWhatsapp = v ?? false),
                    ),
                    const Expanded(
                        child: Text('This is my WhatsApp number (optional)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  ]),
                ),
                const SizedBox(height: 22),
                GradientButton(label: context.tr('continue_btn'), loading: _loading, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}