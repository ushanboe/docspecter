// Step 1: Inventory
// This file DEFINES: OnboardingScreen (StatefulWidget), _OnboardingScreenState
// State variables: _nameController, _locationController, _relationshipController, _selectedIntent, _intentOptions
// Methods: _continueToAtmosphere(), _skipToAtmosphere(), dispose()
//
// This file USES:
// - PersonalizationContext from lib/models/models.dart (fields: entityName, location, relationship, intent)
// - AtmosphereScreen from lib/screens/atmosphere_screen.dart (constructor takes personalizationContext)
//
// Step 2: Connections
// HomeScreen → OnboardingScreen (via Navigator.push)
// OnboardingScreen → AtmosphereScreen (CONTINUE/SKIP both navigate here with PersonalizationContext)
// Navigator.pop(context) → back to HomeScreen (close icon)
//
// AtmosphereScreen constructor: I need to pass PersonalizationContext.
// Looking at the wiring manifest: "OnboardingScreen → AtmosphereScreen: CONTINUE/SKIP → build PersonalizationContext from fields → Navigator.push(AtmosphereScreen(context: personalizationContext))"
// So AtmosphereScreen takes a named param 'context' of type PersonalizationContext... but 'context' is a reserved name in Flutter widgets.
// The wiring manifest says: AtmosphereScreen(context: personalizationContext) — but that would conflict with BuildContext.
// More likely the param is named 'personalizationContext' or 'personalization'. I'll use 'personalizationContext' as a safe named param.
// Actually looking at the spec more carefully: "Navigator.push(AtmosphereScreen(context: personalizationContext))"
// Since AtmosphereScreen is not yet generated, I'll use a reasonable constructor param name.
// I'll use 'personalizationContext' to avoid the BuildContext naming conflict.
//
// Step 3: User Journey Trace
// User arrives from HomeScreen → sees "SET THE SCENE" screen
// User fills in optional fields (name, location, relationship)
// User taps an intent chip → setState updates _selectedIntent
// User taps CONTINUE → builds PersonalizationContext → navigates to AtmosphereScreen
// OR user taps SKIP → builds empty PersonalizationContext with 'just curious' → navigates to AtmosphereScreen
// OR user taps close (X) icon → Navigator.pop back to HomeScreen
//
// Step 4: Layout Sanity
// SingleChildScrollView wraps the Column — no overflow issues
// TextEditingControllers declared as class fields — correct
// All controllers disposed in dispose() — correct
// No nested scrollables
// AppBar with close button + SKIP action

import 'package:flutter/material.dart';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/screens/atmosphere_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _relationshipController = TextEditingController();

  String _selectedIntent = 'seeking contact';

  final List<String> _intentOptions = [
    'seeking contact',
    'looking for closure',
    'exploring the location',
    'documenting for research',
    'just curious',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  void _continueToAtmosphere() {
    final personalizationContext = PersonalizationContext(
      entityName: _nameController.text.trim(),
      location: _locationController.text.trim(),
      relationship: _relationshipController.text.trim(),
      intent: _selectedIntent,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AtmosphereScreen(
          personalizationContext: personalizationContext,
        ),
      ),
    );
  }

  void _skipToAtmosphere() {
    const personalizationContext = PersonalizationContext(
      entityName: '',
      location: '',
      relationship: '',
      intent: 'just curious',
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AtmosphereScreen(
          personalizationContext: personalizationContext,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Color(0xFF6B7280)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'SET THE SCENE',
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 14,
            letterSpacing: 4,
            color: Color(0xFF9CA3AF),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _skipToAtmosphere,
            child: const Text(
              'SKIP',
              style: TextStyle(
                color: Color(0xFF6B21A8),
                letterSpacing: 2,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'WHO ARE YOU CONTACTING?',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B7280),
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 16,
                ),
                decoration: const InputDecoration(
                  hintText: 'A name, or leave blank',
                  hintStyle: TextStyle(color: Color(0xFF374151)),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF374151)),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF6B21A8)),
                  ),
                  filled: false,
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'WHERE ARE YOU?',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B7280),
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _locationController,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 16,
                ),
                decoration: const InputDecoration(
                  hintText: 'Location or address',
                  hintStyle: TextStyle(color: Color(0xFF374151)),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF374151)),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF6B21A8)),
                  ),
                  filled: false,
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'YOUR RELATIONSHIP',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B7280),
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _relationshipController,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 16,
                ),
                decoration: const InputDecoration(
                  hintText: 'e.g. grandmother, former resident',
                  hintStyle: TextStyle(color: Color(0xFF374151)),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF374151)),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF6B21A8)),
                  ),
                  filled: false,
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'YOUR INTENT',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B7280),
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _intentOptions.map((intent) {
                  final isSelected = _selectedIntent == intent;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedIntent = intent),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF6B21A8)
                              : const Color(0xFF374151),
                        ),
                        borderRadius: BorderRadius.circular(2),
                        color: isSelected
                            ? const Color(0xFF1A0A2E)
                            : Colors.transparent,
                      ),
                      child: Text(
                        intent,
                        style: TextStyle(
                          fontSize: 12,
                          color: isSelected
                              ? const Color(0xFFE2E8F0)
                              : const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _continueToAtmosphere,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6B21A8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'CONTINUE',
                    style: TextStyle(
                      fontFamily: 'Cinzel',
                      fontSize: 13,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}