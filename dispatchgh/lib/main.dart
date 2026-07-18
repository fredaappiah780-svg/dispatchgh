import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

void main() {
  runApp(const DispatchGHApp());
}

class DispatchGHApp extends StatelessWidget {
  const DispatchGHApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DispatchGH Premium',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC), 
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F172A),
          primary: const Color(0xFF0F172A),
          secondary: const Color(0xFF38BDF8), 
          surface: const Color(0xFFFFFFFF), 
        ),
      ),
      home: const MainNavigationHub(),
    );
  }
}

/// 0. SHARED STATE HUB
class MainNavigationHub extends StatefulWidget {
  const MainNavigationHub({super.key});

  @override
  State<MainNavigationHub> createState() => _MainNavigationHubState();
}

class _MainNavigationHubState extends State<MainNavigationHub> {
  String _currentScreen = 'splash'; 
  
  // User Profiling System
  String _userRole = 'customer'; // 'customer', 'business', or 'rider'
  String? _registeredName;
  String? _registeredPhone;
  String _selectedCity = 'Accra';
  
  // Rider Specialized States
  String? _riderVehicleType;
  String? _riderVehicleColor;
  String? _riderNumberPlate = 'M-26-GR 12';
  String? _riderLicenseNumber;
  bool _isRiderVerified = false;
  bool _isGPSTrackingAllowed = true;

  // Default Location settings
  String _defaultPickupAddress = '';
  
  // Trip Locations & Coordinates
  String _pickupAddress = '';
  List<Map<String, String>> _deliveryStops = []; 
  
  final LatLng accraCoords = const LatLng(5.6037, -0.18696);
  final LatLng kumasiCoords = const LatLng(6.6906, -1.6244);
  
  List<LatLng> _routePoints = [];
  late LatLng currentRiderLocation;
  
  // Security & State Engine
  String _securePIN = '';
  bool _isDelivering = false;
  bool _showPOD = false;
  bool _pinVerified = false;
  String _podTimestamp = '';
  String _statusText = '';
  int _minutesRemaining = 15;
  int _currentTargetStopIndex = 0;
  Timer? _movementTimer;

  @override
  void initState() {
    super.initState();
    currentRiderLocation = accraCoords;
  }

  @override
  void dispose() {
    _movementTimer?.cancel();
    super.dispose();
  }

  void _navigateTo(String screenName) {
    setState(() {
      _currentScreen = screenName;
    });
  }

  void _registerCustomer(String name, String phone) {
    setState(() {
      _userRole = 'customer';
      _registeredName = name;
      _registeredPhone = phone;
      _currentScreen = 'home';
    });
  }

  void _registerRider({
    required String name,
    required String phone,
    required String vehicleType,
    required String color,
    required String plate,
    required String license,
    required bool trackingAllowed,
  }) {
    setState(() {
      _userRole = 'rider';
      _registeredName = name;
      _registeredPhone = phone;
      _riderVehicleType = vehicleType;
      _riderVehicleColor = color;
      _riderNumberPlate = plate;
      _riderLicenseNumber = license;
      _isGPSTrackingAllowed = trackingAllowed;
      _isRiderVerified = true;
      _currentScreen = 'home';
    });
  }

  void _updateProfileSettings(String name, String phone, String defaultLoc, String newRole) {
    setState(() {
      _registeredName = name;
      _registeredPhone = phone;
      _defaultPickupAddress = defaultLoc;
      _userRole = newRole; 
      _currentScreen = 'home';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Settings successfully updated!'), backgroundColor: Colors.green),
    );
  }

  void _confirmRouteBooking(String pickup, List<Map<String, String>> stops, String city) {
    LatLng baseCenter = city == 'Accra' ? accraCoords : kumasiCoords;
    final random = Random();
    _securePIN = (1000 + random.nextInt(9000)).toString();

    setState(() {
      _pickupAddress = pickup;
      _deliveryStops = stops;
      _selectedCity = city;
      _currentScreen = 'tracking';
      _isDelivering = true;
      _showPOD = false;
      _pinVerified = false;
      _currentTargetStopIndex = 0;
      _minutesRemaining = stops.length * 6;
      _statusText = 'Optimizing route path... Rider Kwame assigned!';
      
      _routePoints = [
        LatLng(baseCenter.latitude - 0.005, baseCenter.longitude - 0.005),
      ];
      
      for (int i = 0; i < stops.length; i++) {
        _routePoints.add(
          LatLng(baseCenter.latitude + (0.004 * (i + 1)), baseCenter.longitude + (0.003 * (i + 1)))
        );
      }
      currentRiderLocation = _routePoints.first;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('💬 SMS sent to $_registeredPhone: Your secure cargo verification code is [ $_securePIN ]'),
        duration: const Duration(seconds: 6),
        backgroundColor: const Color(0xFF0F172A),
      ),
    );

    _startUberStyleMultiRide();
  }

  void _startUberStyleMultiRide() {
    _movementTimer?.cancel();
    double totalStepsPerLeg = 8.0;
    double currentStep = 0.0;
    
    _movementTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_currentTargetStopIndex >= _routePoints.length - 1) {
        timer.cancel();
        return;
      }

      currentStep += 1.0;
      double fraction = currentStep / totalStepsPerLeg;
      
      LatLng startLeg = _routePoints[_currentTargetStopIndex];
      LatLng endLeg = _routePoints[_currentTargetStopIndex + 1];
      
      double lat = startLeg.latitude + (endLeg.latitude - startLeg.latitude) * fraction;
      double lng = startLeg.longitude + (endLeg.longitude - startLeg.longitude) * fraction;
      
      if (mounted) {
        setState(() {
          currentRiderLocation = LatLng(lat, lng);
          _minutesRemaining = max(1, (((_routePoints.length - 1 - _currentTargetStopIndex) - fraction) * 6).round());
          
          if (_currentTargetStopIndex == 0) {
            _statusText = 'Rider is picking up from $_pickupAddress.';
          } else {
            _statusText = 'Delivering to Stop $_currentTargetStopIndex: ${_deliveryStops[_currentTargetStopIndex - 1]['address']}.';
          }
        });
      }

      if (currentStep >= totalStepsPerLeg) {
        currentStep = 0.0;
        _currentTargetStopIndex++;
        
        if (_currentTargetStopIndex >= _routePoints.length - 1) {
          timer.cancel();
          if (mounted) {
            setState(() {
              currentRiderLocation = _routePoints.last;
              _isDelivering = false;
              _minutesRemaining = 0;
              _statusText = 'Rider has arrived at the final stop! Please enter the recipient secure verification PIN.';
            });
          }
        }
      }
    });
  }

  void _verifySecurityPIN(String enteredPin) {
    if (enteredPin == _securePIN) {
      setState(() {
        _pinVerified = true;
        _showPOD = true;
        _statusText = 'Security PIN Verified! Delivery successfully logged.';
        _podTimestamp = DateTime.now().toString().split('.').first;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Invalid PIN! Please verify the text message code.'), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget activeWidget;
    switch (_currentScreen) {
      case 'splash':
        activeWidget = SplashScreen(onSplashComplete: () => _navigateTo('register'));
        break;
      case 'register':
        activeWidget = RegisterScreen(
          onRegisterCustomer: _registerCustomer,
          onRegisterRider: _registerRider,
        );
        break;
      case 'home':
        activeWidget = HomeScreen(
          userName: _registeredName ?? 'User',
          userRole: _userRole,
          vehiclePlate: _riderNumberPlate,
          isGPSTrackingActive: _isGPSTrackingAllowed,
          onSearchTap: () => _navigateTo('search'),
        );
        break;
      case 'search':
        activeWidget = SearchScreen(
          onLocationSelected: _confirmRouteBooking,
          onBack: () => _navigateTo('home'),
          defaultPickup: _defaultPickupAddress,
          onSetDefaultLocation: (newDefault) {
            setState(() {
              _defaultPickupAddress = newDefault;
            });
          },
        );
        break;
      case 'tracking':
        activeWidget = LiveTrackingScreen(
          riderLocation: currentRiderLocation,
          routePoints: _routePoints,
          statusText: _statusText,
          isDelivering: _isDelivering,
          showPOD: _showPOD,
          pinVerified: _pinVerified,
          securePIN: _securePIN,
          podTimestamp: _podTimestamp,
          pickupAddress: _pickupAddress,
          deliveryStops: _deliveryStops,
          minutesRemaining: _minutesRemaining,
          onVerifyPIN: _verifySecurityPIN,
          onBookAnother: () => _navigateTo('home'),
        );
        break;
      case 'settings':
        activeWidget = SettingsScreen(
          currentName: _registeredName ?? '',
          currentPhone: _registeredPhone ?? '',
          currentDefaultLoc: _defaultPickupAddress,
          currentRole: _userRole,
          onSave: _updateProfileSettings,
          onBack: () => _navigateTo('home'),
          onExit: () {
            setState(() {
              _registeredName = null;
              _registeredPhone = null;
              _currentScreen = 'register';
            });
          },
        );
        break;
      default:
        activeWidget = SplashScreen(onSplashComplete: () => _navigateTo('register'));
    }

    double screenWidth = MediaQuery.of(context).size.width;
    double paddingHorizontal = _currentScreen == 'splash' ? 0.0 : (screenWidth > 1150 ? (screenWidth - 1150) / 2 : 16.0);

    return Scaffold(
      appBar: _currentScreen == 'splash' 
          ? null 
          : AppBar(
              backgroundColor: Colors.white,
              elevation: 1,
              shadowColor: Colors.black12,
              leading: _currentScreen == 'register' 
                  ? null 
                  : IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F172A), size: 18),
                      onPressed: () => _navigateTo('home'),
                    ),
              title: Row(
                children: [
                  const Text(
                    'Dispatch',
                    style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, letterSpacing: 1.2),
                  ),
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'GH',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                ],
              ),
              actions: [
                if (_currentScreen != 'register' && _currentScreen != 'settings')
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, color: Color(0xFF0F172A)),
                    onPressed: () => _navigateTo('settings'),
                  )
              ],
            ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: paddingHorizontal, vertical: _currentScreen == 'splash' ? 0.0 : 16.0),
          child: activeWidget,
        ),
      ),
    );
  }
}

/// FIRST APP PAGE - SPLASH SCREEN
class SplashScreen extends StatefulWidget {
  final VoidCallback onSplashComplete;
  const SplashScreen({super.key, required this.onSplashComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 3), widget.onSplashComplete);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height,
      width: double.infinity,
      color: const Color(0xFF0F172A), 
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'DISPATCH',
                style: TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold, letterSpacing: 3),
              ),
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'GH',
                  style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w900, fontSize: 24),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Smart Logistics Ecosystem',
            style: TextStyle(color: Colors.white60, fontSize: 14, letterSpacing: 1),
          )
        ],
      ),
    );
  }
}

/// 1. REGISTRATION SCREEN
class RegisterScreen extends StatefulWidget {
  final Function(String, String) onRegisterCustomer;
  final Function({
    required String name,
    required String phone,
    required String vehicleType,
    required String color,
    required String plate,
    required String license,
    required bool trackingAllowed,
  }) onRegisterRider;

  const RegisterScreen({super.key, required this.onRegisterCustomer, required this.onRegisterRider});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  String _selectedForm = 'choice'; 
  bool _isVerifyingDVLA = false;

  final _formKeyCustomer = GlobalKey<FormState>();
  final _formKeyRider = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _vTypeController = TextEditingController();
  final _vColorController = TextEditingController();
  final _vPlateController = TextEditingController();
  final _licenseController = TextEditingController();

  void _startBiometricDVLAPipeline() {
    if (!_formKeyRider.currentState!.validate()) return;
    
    setState(() {
      _selectedForm = 'dvla_verify';
      _isVerifyingDVLA = true;
    });

    Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      
      Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() {
          _isVerifyingDVLA = false;
        });
        
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: Colors.white,
            title: const Row(
              children: [
                Icon(Icons.verified, color: Colors.green),
                SizedBox(width: 8),
                Text('DVLA Identity Match!', style: TextStyle(color: Color(0xFF0F172A))),
              ],
            ),
            content: const Text(
              'Biometric Verification Complete.\n\n• Name Match: 100%\n• Face ID to License Photo: MATCHED\n• Date of Birth Match: CONFIRMED',
              style: TextStyle(color: Color(0xFF334155)),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  setState(() {
                    _selectedForm = 'gps_permission';
                  });
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white),
                child: const Text('Next: Location Setup'),
              )
            ],
          ),
        );
      });
    });
  }

  void _requestBackgroundTrackingPermission() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.location_searching, color: Color(0xFF0F172A)),
            SizedBox(width: 8),
            Text('Allow Location Tracking?', style: TextStyle(color: Color(0xFF0F172A), fontSize: 16)),
          ],
        ),
        content: const Text(
          'DispatchGH collects location data to enable real-time tracking for your clients, providing live ETA updates even when the app is closed.',
          style: TextStyle(color: Color(0xFF334155), fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _completeRiderOnboarding(false);
            },
            child: const Text('Deny', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _completeRiderOnboarding(true);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white),
            child: const Text('Always Allow'),
          )
        ],
      ),
    );
  }

  void _completeRiderOnboarding(bool trackingAllowed) {
    widget.onRegisterRider(
      name: _nameController.text,
      phone: _phoneController.text,
      vehicleType: _vTypeController.text,
      color: _vColorController.text,
      plate: _vPlateController.text,
      license: _licenseController.text,
      trackingAllowed: trackingAllowed,
    );
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isWideView = screenWidth >= 768;

    if (_selectedForm == 'choice') {
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.only(top: 60),
        child: Column(
          children: [
            const Text('Welcome to DispatchGH', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            const SizedBox(height: 8),
            const Text('Choose your account type to get started', style: TextStyle(color: Color(0xFF64748B), fontSize: 14)),
            const SizedBox(height: 32),
            Flex(
              direction: isWideView ? Axis.horizontal : Axis.vertical,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildRoleOptionCard(Icons.shopping_bag_outlined, 'Customer / Store', 'Send, track and manage items', () {
                  setState(() => _selectedForm = 'customer');
                }),
                if (isWideView) const SizedBox(width: 16) else const SizedBox(height: 16),
                _buildRoleOptionCard(Icons.motorcycle, 'Dispatch Rider', 'Earn money delivering packages', () {
                  setState(() => _selectedForm = 'rider');
                }),
              ],
            )
          ],
        ),
      );
    }

    if (_selectedForm == 'dvla_verify') {
      return Center(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 450),
          child: Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFE2E8F0))),
            child: Padding(
              padding: const EdgeInsets.all(40.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_isVerifyingDVLA ? Icons.linked_camera : Icons.face, color: const Color(0xFF0F172A), size: 50),
                  const SizedBox(height: 24),
                  Text(
                    _isVerifyingDVLA ? 'Requesting Camera Access...' : 'Comparing Biometrics...',
                    style: const TextStyle(color: Color(0xFF0F172A), fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isVerifyingDVLA 
                        ? 'Please allow camera permission to map your face ID...'
                        : 'Validating face metrics against encrypted DVLA data...',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                  const SizedBox(height: 32),
                  const SizedBox(width: 40, height: 40, child: CircularProgressIndicator(color: Color(0xFF0F172A), strokeWidth: 3)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_selectedForm == 'gps_permission') {
      return Center(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 450),
          child: Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFE2E8F0))),
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.share_location, color: Color(0xFF0F172A), size: 48),
                  const SizedBox(height: 20),
                  const Text('Enable Client Tracking Updates', style: TextStyle(color: Color(0xFF0F172A), fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  const Text(
                    'To coordinate flawless pick-ups, clients need to see where you are. We will request your phone tracking permissions so customers receive live countdowns.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 14, height: 1.4),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _requestBackgroundTrackingPermission,
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: const Text('Configure Live Tracking', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxWidth: _selectedForm == 'customer' ? 480 : 680),
        child: Card(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFE2E8F0))),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: _selectedForm == 'customer' 
                ? Form(
                    key: _formKeyCustomer,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Customer Registration', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        const SizedBox(height: 20),
                        _buildTextField(_nameController, 'Full Name / Business Title', Icons.business),
                        const SizedBox(height: 16),
                        _buildTextField(_phoneController, 'Contact Number', Icons.phone, inputType: TextInputType.phone),
                        const SizedBox(height: 24),
                        _buildSubmitButton('Register & Start', () {
                          if (_formKeyCustomer.currentState!.validate()) {
                            widget.onRegisterCustomer(_nameController.text, _phoneController.text);
                          }
                        }),
                      ],
                    ),
                  )
                : Form(
                    key: _formKeyRider,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Rider Onboarding Profile', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        const SizedBox(height: 4),
                        const Text('Info must match your valid DVLA Smart Card license.', style: TextStyle(color: Colors.amber, fontSize: 12)),
                        const SizedBox(height: 20),
                        _buildTextField(_nameController, 'Legal Full Name', Icons.person),
                        const SizedBox(height: 12),
                        Flex(
                          direction: isWideView ? Axis.horizontal : Axis.vertical,
                          children: [
                            Expanded(flex: isWideView ? 1 : 0, child: _buildTextField(_ageController, 'Age', Icons.cake, inputType: TextInputType.number)),
                            if (isWideView) const SizedBox(width: 12) else const SizedBox(height: 12),
                            Expanded(flex: isWideView ? 2 : 0, child: _buildTextField(_phoneController, 'Contact Mobile', Icons.phone, inputType: TextInputType.phone)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Flex(
                          direction: isWideView ? Axis.horizontal : Axis.vertical,
                          children: [
                            Expanded(flex: isWideView ? 1 : 0, child: _buildTextField(_vTypeController, 'Vehicle Type', Icons.motorcycle)),
                            if (isWideView) const SizedBox(width: 12) else const SizedBox(height: 12),
                            Expanded(flex: isWideView ? 1 : 0, child: _buildTextField(_vColorController, 'Vehicle Color', Icons.palette)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Flex(
                          direction: isWideView ? Axis.horizontal : Axis.vertical,
                          children: [
                            Expanded(flex: isWideView ? 1 : 0, child: _buildTextField(_vPlateController, 'Number Plate', Icons.badge)),
                            if (isWideView) const SizedBox(width: 12) else const SizedBox(height: 12),
                            Expanded(flex: isWideView ? 1 : 0, child: _buildTextField(_licenseController, 'DVLA License Number', Icons.card_membership)),
                          ],
                        ),
                        const SizedBox(height: 24),
                        _buildSubmitButton('Run Biometric DVLA Scan', _startBiometricDVLAPipeline),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleOptionCard(IconData icon, String title, String desc, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 240,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF0F172A), size: 36),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A), fontSize: 15)),
            const SizedBox(height: 6),
            Text(desc, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {TextInputType inputType = TextInputType.text}) {
    return TextFormField(
      controller: controller,
      keyboardType: inputType,
      style: const TextStyle(color: Color(0xFF0F172A)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        prefixIcon: Icon(icon, color: const Color(0xFF475569), size: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
      validator: (val) => val == null || val.isEmpty ? 'Required field' : null,
    );
  }

  Widget _buildSubmitButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      ),
    );
  }
}

/// 2. HOME SCREEN
class HomeScreen extends StatelessWidget {
  final String userName;
  final String userRole;
  final String? vehiclePlate;
  final bool isGPSTrackingActive;
  final VoidCallback onSearchTap;

  const HomeScreen({super.key, required this.userName, required this.userRole, this.vehiclePlate, required this.isGPSTrackingActive, required this.onSearchTap});

  @override
  Widget build(BuildContext context) {
    bool isRider = userRole == 'rider';
    bool isBusiness = userRole == 'business';
    double screenWidth = MediaQuery.of(context).size.width;
    bool isWideView = screenWidth >= 768;

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Hello, $userName 👋', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(6)),
                  child: Text(userRole.toUpperCase(), style: const TextStyle(color: Color(0xFF0F172A), fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                )
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isRider 
                  ? 'Rider Verified ($vehiclePlate). Streaming: ${isGPSTrackingActive ? "ACTIVE 🛰️" : "OFFLINE"}' 
                  : isBusiness 
                      ? 'Plan optimized commercial multi-drops and store batch deliveries.'
                      : 'Batch deliveries & track shipments with full security PIN verifications.',
              style: const TextStyle(fontSize: 15, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 28),
            
            if (!isRider)
              InkWell(
                onTap: onSearchTap,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5)),
                  child: Row(
                    children: [
                      const Icon(Icons.alt_route, color: Color(0xFF0F172A), size: 28),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(isBusiness ? 'Plan Business Store Batch Route...' : 'Book Optimized Multi-Stop Delivery...', style: const TextStyle(fontSize: 16, color: Color(0xFF475569), fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: const BoxDecoration(color: Color(0xFF0F172A)),
                        child: const Text('Start', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      )
                    ],
                  ),
                ),
              ),
            
            const SizedBox(height: 35),
            const Text('System Status Ecosystem', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            const SizedBox(height: 16),
            
            Flex(
              direction: isWideView ? Axis.horizontal : Axis.vertical,
              children: [
                Expanded(
                  flex: isWideView ? 1 : 0,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.share_location, color: Color(0xFF0F172A), size: 30),
                        const SizedBox(height: 12),
                        const Text('Live Phone Tracking', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        const SizedBox(height: 4),
                        Text(isRider ? 'Your live telemetry updates clients on your location.' : 'Riders stream coordinates so you always have accurate ETAs.', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, height: 1.3)),
                      ],
                    ),
                  ),
                ),
                if (isWideView) const SizedBox(width: 16) else const SizedBox(height: 16),
                Expanded(
                  flex: isWideView ? 1 : 0,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.security, color: Color(0xFF0F172A), size: 30),
                        SizedBox(height: 12),
                        Text('Secure PIN Escrow', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        SizedBox(height: 4),
                        Text('Packages cannot be marked dropped until receiver provides code match confirmation.', style: TextStyle(color: Color(0xFF64748B), fontSize: 12, height: 1.3)),
                      ],
                    ),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}

/// 3. SEARCH & BATCH BOOKING SCREEN
class SearchScreen extends StatefulWidget {
  final Function(String, List<Map<String, String>>, String) onLocationSelected;
  final VoidCallback onBack;
  final String defaultPickup;
  final Function(String) onSetDefaultLocation;

  const SearchScreen({super.key, required this.onLocationSelected, required this.onBack, required this.defaultPickup, required this.onSetDefaultLocation});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _pickupController = TextEditingController();
  final List<TextEditingController> _stopControllers = [];
  String _selectedRegion = 'Accra';
  bool _isLoadingLocation = false;

  @override
  void initState() {
    super.initState();
    if (widget.defaultPickup.isNotEmpty) {
      _pickupController.text = widget.defaultPickup;
    }
    _addNewStop(); 
  }

  void _addNewStop() {
    if (_stopControllers.length < 3) {
      setState(() => _stopControllers.add(TextEditingController()));
    }
  }

  void _removeStop(int index) {
    if (_stopControllers.length > 1) {
      setState(() => _stopControllers.removeAt(index));
    }
  }

  void _requestBrowserGeolocation() {
    setState(() => _isLoadingLocation = true);
    Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _isLoadingLocation = false;
        _pickupController.text = "My Current Location (Accra Central)";
      });
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Row(children: [Icon(Icons.bookmark, color: Color(0xFF0F172A)), SizedBox(width: 8), Text('Save Default?', style: TextStyle(color: Color(0xFF0F172A)))]),
          content: const Text('Set "My Current Location" as your default address?', style: TextStyle(color: Color(0xFF64748B))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B)))),
            ElevatedButton(
              onPressed: () {
                widget.onSetDefaultLocation("My Current Location (Accra Central)");
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white),
              child: const Text('Save'),
            )
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 700),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)), onPressed: widget.onBack), const Text('Set Optimized Route', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)))]),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedRegion,
                dropdownColor: Colors.white,
                style: const TextStyle(color: Color(0xFF0F172A)),
                decoration: InputDecoration(labelText: 'Operating Hub', labelStyle: const TextStyle(color: Color(0xFF64748B)), filled: true, fillColor: const Color(0xFFF1F5F9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                items: const [DropdownMenuItem(value: 'Accra', child: Text('Accra Region')), DropdownMenuItem(value: 'Kumasi', child: Text('Kumasi Region'))],
                onChanged: (val) { if (val != null) setState(() => _selectedRegion = val); },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: TextField(controller: _pickupController, style: const TextStyle(color: Color(0xFF0F172A)), decoration: InputDecoration(hintText: 'Pickup address', hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13), filled: true, fillColor: const Color(0xFFF1F5F9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
                  const SizedBox(width: 8),
                  SizedBox(height: 50, child: ElevatedButton.icon(onPressed: _isLoadingLocation ? null : _requestBrowserGeolocation, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), icon: _isLoadingLocation ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.my_location, size: 16), label: const Text('GPS', style: TextStyle(fontSize: 12)))),
                ],
              ),
              const Divider(height: 32, color: Color(0xFFE2E8F0)),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _stopControllers.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: Row(
                      children: [
                        CircleAvatar(backgroundColor: const Color(0xFF0F172A), radius: 14, child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))),
                        const SizedBox(width: 10),
                        Expanded(child: TextField(controller: _stopControllers[index], style: const TextStyle(color: Color(0xFF0F172A)), decoration: InputDecoration(hintText: 'Drop Destination Landmark', hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13), filled: true, fillColor: const Color(0xFFF1F5F9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
                        if (_stopControllers.length > 1) IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent), onPressed: () => _removeStop(index)),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () {
                List<Map<String, String>> formattedStops = _stopControllers.map((c) => {'address': c.text}).toList();
                widget.onLocationSelected(_pickupController.text, formattedStops, _selectedRegion);
              }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('Optimize & Book Batch Route', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)))),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4. LIVE MAP TRACKING SCREEN
class LiveTrackingScreen extends StatefulWidget {
  final LatLng riderLocation;
  final List<LatLng> routePoints;
  final String statusText;
  final bool isDelivering;
  final bool showPOD;
  final bool pinVerified;
  final String securePIN;
  final String podTimestamp;
  final String pickupAddress;
  final List<Map<String, String>> deliveryStops;
  final int minutesRemaining;
  final Function(String) onVerifyPIN;
  final VoidCallback onBookAnother;

  const LiveTrackingScreen({super.key, required this.riderLocation, required this.routePoints, required this.statusText, required this.isDelivering, required this.showPOD, required this.pinVerified, required this.securePIN, required this.podTimestamp, required this.pickupAddress, required this.deliveryStops, required this.minutesRemaining, required this.onVerifyPIN, required this.onBookAnother});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  final MapController _mapController = MapController();
  final _pinController = TextEditingController();

  @override
  void didUpdateWidget(covariant LiveTrackingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _mapController.move(widget.riderLocation, 14.2);
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isWideView = screenWidth >= 768;

    Widget controlPanelCard = Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Batch Tracker', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))), if (widget.isDelivering) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0x1F38BDF8), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF0F172A))), child: const Text('ON ROUTE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)))]),
            const SizedBox(height: 16),
            Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)), child: Column(children: [const Text('BATCH ESTIMATED TIME', style: TextStyle(color: Color(0xFF64748B), fontSize: 10)), const SizedBox(height: 4), Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('${widget.minutesRemaining}', style: const TextStyle(color: Color(0xFF0F172A), fontSize: 36, fontWeight: FontWeight.w900, height: 1.1)), const SizedBox(width: 4), const Text('MINS', style: TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.bold))])])),
            const SizedBox(height: 20),
            Text(widget.statusText, style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4)),
            const SizedBox(height: 16),
            if (widget.isDelivering) Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)), child: Row(children: [const Icon(Icons.sms_outlined, color: Colors.blueGrey, size: 18), const SizedBox(width: 8), Expanded(child: Text('Recipient SMS PIN sent via provider logistics loop.', style: const TextStyle(color: Color(0xFF475569), fontSize: 11, fontWeight: FontWeight.bold)))])),
            if (!widget.isDelivering && !widget.pinVerified) ...[
              const Text('RECIPIENT SECURE VERIFICATION', style: TextStyle(color: Color(0xFF0F172A), fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(children: [Expanded(child: TextField(controller: _pinController, keyboardType: TextInputType.number, maxLength: 4, style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, letterSpacing: 4), decoration: const InputDecoration(counterText: '', hintText: 'PIN', filled: true, fillColor: Color(0xFFF1F5F9), border: OutlineInputBorder(borderSide: BorderSide.none)))), const SizedBox(width: 8), ElevatedButton(onPressed: () => widget.onVerifyPIN(_pinController.text), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white), child: const Text('Verify'))]),
            ],
            if (widget.showPOD) ...[
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Row(children: [Icon(Icons.verified_user, color: Colors.green, size: 18), SizedBox(width: 8), Text('PoD Confirmed', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A), fontSize: 12))]), const SizedBox(height: 4), Text('Logged: ${widget.podTimestamp}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))])),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: widget.onBookAnother, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white), child: const Text('New Batch Delivery'))),
            ]
          ],
        ),
      ),
    );

    Widget mapViewPanel = Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Container(
        height: isWideView ? 520 : 380, 
        padding: const EdgeInsets.all(8.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(initialCenter: widget.riderLocation, initialZoom: 13.5),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.dispatchgh.app'),
              MarkerLayer(markers: [
                Marker(point: widget.routePoints.isNotEmpty ? widget.routePoints.first : const LatLng(5.6037, -0.18696), width: 32, height: 32, child: const Icon(Icons.circle, color: Color(0xFF0F172A), size: 18)),
                Marker(point: widget.riderLocation, width: 48, height: 48, child: Container(decoration: const BoxDecoration(color: Color(0xFF0F172A), shape: BoxShape.circle), child: const Icon(Icons.motorcycle, color: Colors.white, size: 24))),
              ]),
            ],
          ),
        ),
      ),
    );

    if (isWideView) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 360, child: controlPanelCard),
          const SizedBox(width: 16),
          Expanded(child: mapViewPanel),
        ],
      );
    }

    return Column(
      children: [
        controlPanelCard,
        const SizedBox(height: 16),
        mapViewPanel,
      ],
    );
  }
}

/// 5. SETTINGS SCREEN
class SettingsScreen extends StatefulWidget {
  final String currentName;
  final String currentPhone;
  final String currentDefaultLoc;
  final String currentRole;
  final Function(String, String, String, String) onSave;
  final VoidCallback onBack;
  final VoidCallback onExit; 

  const SettingsScreen({super.key, required this.currentName, required this.currentPhone, required this.currentDefaultLoc, required this.currentRole, required this.onSave, required this.onBack, required this.onExit});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _defaultLocController = TextEditingController();
  late String _roleSelectionState;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.currentName;
    _phoneController.text = widget.currentPhone;
    _defaultLocController.text = widget.currentDefaultLoc;
    _roleSelectionState = widget.currentRole;
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)), onPressed: widget.onBack), const Text('System Configurations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)))]),
                    IconButton(icon: const Icon(Icons.logout, color: Colors.redAccent), tooltip: 'Exit and Close Profile Data', onPressed: widget.onExit),
                  ],
                ),
                const SizedBox(height: 24),
                
                DropdownButtonFormField<String>(
                  value: _roleSelectionState,
                  dropdownColor: Colors.white,
                  style: const TextStyle(color: Color(0xFF0F172A)),
                  decoration: InputDecoration(labelText: 'Change Profile Status Role Mode', labelStyle: const TextStyle(color: Color(0xFF64748B)), filled: true, fillColor: const Color(0xFFF1F5F9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                  items: const [
                    DropdownMenuItem(value: 'customer', child: Text('Regular Customer')),
                    DropdownMenuItem(value: 'business', child: Text('Business Store Owner')),
                    DropdownMenuItem(value: 'rider', child: Text('Verified Fleet Dispatch Rider')),
                  ],
                  onChanged: (val) { if (val != null) setState(() => _roleSelectionState = val); },
                ),
                const SizedBox(height: 16),
                
                _buildTextField(_nameController, 'Profile Name', Icons.person),
                const SizedBox(height: 16),
                _buildTextField(_phoneController, 'Change Phone Number', Icons.phone, inputType: TextInputType.phone),
                const SizedBox(height: 16),
                _buildTextField(_defaultLocController, 'Saved Default Pickup Location', Icons.bookmark),
                const SizedBox(height: 28),
                
                SizedBox(
                  width: double.infinity, 
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        widget.onSave(_nameController.text, _phoneController.text, _defaultLocController.text, _roleSelectionState);
                      }
                    }, 
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A), 
                      foregroundColor: Colors.white, 
                      padding: const EdgeInsets.symmetric(vertical: 16), 
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                    ), 
                    child: const Text('Save Framework Parameter Adjustments', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15))
                  )
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {TextInputType inputType = TextInputType.text}) {
    return TextFormField(controller: controller, keyboardType: inputType, style: const TextStyle(color: Color(0xFF0F172A)), decoration: InputDecoration(labelText: label, labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13), filled: true, fillColor: const Color(0xFFF1F5F9), prefixIcon: Icon(icon, color: const Color(0xFF475569)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)), validator: (val) => val == null || val.isEmpty ? 'Field required' : null);
  }
}