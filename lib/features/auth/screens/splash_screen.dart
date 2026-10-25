import 'package:flutter/material.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<Map<String, String>> _slides = [
    {
      'subtitle': 'CLEARANCE MEALS & FREE DONATIONS',
      'title': 'Save on Food Costs, Rescue Unsold Meals',
      'desc': 'Local bakeries, campus cafeterias, and eateries post surplus batches near closing time at 50% to 70% off or as 100% Free Food Aid.',
      'tag': 'UN SDG 2: Zero Hunger',
    },
    {
      'subtitle': 'NO COMMISSIONS & NO DOUBLE-BOOKING',
      'title': 'Reliable Self-Pickup with Dynamic QR Passes',
      'desc': 'Reserving food locks stock immediately. You receive a single-use dynamic QR pass with a collection deadline. Show it at the counter for instant verified handoff.',
      'tag': 'Zero-Fraud Verification',
    },
    {
      'subtitle': 'ENVIRONMENTAL IMPACT BENCHMARK',
      'title': 'Fight Landfill Waste Around UTeM Campuses',
      'desc': 'In Malaysia, 17,000 tonnes of food are discarded daily (SWCorp). SecondPlate redirects edible campus meals, preventing tons of methane (CH4) greenhouse gas emissions.',
      'tag': 'UN SDG 12: Responsible Consumption',
    },
  ];

  void _onNextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const darkGreen = Color(0xFF0F3822);
    const accentGreen = Color(0xFF88AB4C);

    return Scaffold(
      backgroundColor: darkGreen,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Top Bar: Back arrow & Skip to Sign In
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: accentGreen),
                    onPressed: () {
                      if (_currentPage > 0) {
                        _pageController.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      } else {
                        Navigator.pop(context);
                      }
                    },
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                      );
                    },
                    child: const Text(
                      'Skip to Sign In',
                      style: TextStyle(color: accentGreen, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // PageView for the 3 Splash screens
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Icon Box Placeholder
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: accentGreen.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            index == 0 ? Icons.shopping_bag_outlined : index == 1 ? Icons.qr_code_2 : Icons.public,
                            color: accentGreen,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 30),
                        Text(
                          slide['subtitle']!,
                          style: const TextStyle(color: accentGreen, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide['title']!,
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          slide['desc']!,
                          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 30),
                        // Tag badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            border: Border.all(color: accentGreen),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            slide['tag']!,
                            style: const TextStyle(color: accentGreen, fontSize: 11),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Page Indicators (Dots)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (index) => Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentPage == index ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _currentPage == index ? accentGreen : Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30),

              // Continue / Get Started Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentGreen,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  onPressed: _onNextPage,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _currentPage == 2 ? 'Get Started · Sign In' : 'Continue',
                        style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward, size: 18, color: Colors.black87),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Create New Account link at bottom
              TextButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => const RegisterScreen()),
                  );
                },
                child: const Text(
                  'Create New Account',
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}