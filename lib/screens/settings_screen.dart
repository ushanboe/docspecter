// Step 1: Inventory
// This file DEFINES: SettingsScreen (StatefulWidget + State), _SectionHeader (private widget)
// State variables: _selectedProvider, _apiKeyController, _customUrlController, _selectedModel, _testStatus, _audioEnabled, _sfxEnabled, _isTesting
// Methods: initState, dispose, _loadSettings, _saveSettings, _modelsForProvider, _testConnection, _confirmClearArchive, _confirmDeleteModel, build
//
// This file USES:
//   - AiProvider enum from lib/models/models.dart (displayName, keyLabel, values, onDevice, custom)
//   - AiChatService.instance.testConnection() from lib/services/ai_chat_service.dart
//   - SessionArchiveService.instance.clearAll() from lib/services/session_archive_service.dart
//   - ModelDownloadService.instance.deleteModel() from lib/services/model_download_service.dart
//   - AudioService.instance.setEnabled(), AudioService.instance.setSfxEnabled() from lib/services/audio_service.dart
//   - ModelDownloadScreen from lib/screens/model_download_screen.dart
//   - SharedPreferences for persistence
//
// Step 2: Connections
// Navigated TO from HomeScreen (settings icon)
// Navigates TO ModelDownloadScreen on model delete (pushAndRemoveUntil)
// Back navigation: AppBar leading back button (Navigator.pop)
//
// Step 3: User Journey Trace
// User opens Settings → initState loads SharedPreferences → UI populated
// User changes provider dropdown → setState, update model list, save to prefs
// User pastes API key → onChanged saves to prefs
// User selects model → setState, save to prefs
// User taps TEST CONNECTION → _testConnection() → AiChatService.testConnection() → update _testStatus
// User toggles audio → setState, save to prefs, call AudioService.setEnabled()
// User toggles SFX → setState, save to prefs, call AudioService.setSfxEnabled()
// User taps Clear All Sessions → confirm dialog → SessionArchiveService.clearAll() → SnackBar
// User taps Delete AI Model → confirm dialog → ModelDownloadService.deleteModel() → navigate to ModelDownloadScreen
//
// Step 4: Layout Sanity
// Scaffold > AppBar + SafeArea > ListView — no unbounded scrollable conflicts
// All TextEditingControllers declared as class fields, disposed in dispose()
// DropdownButton items must always contain the current value — handle provider change resetting model

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/ai_chat_service.dart';
import 'package:docspecter/services/session_archive_service.dart';
import 'package:docspecter/services/model_download_service.dart';
import 'package:docspecter/services/audio_service.dart';
import 'package:docspecter/screens/model_download_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AiProvider _selectedProvider = AiProvider.onDevice;
  final TextEditingController _apiKeyController = TextEditingController();
  final TextEditingController _customUrlController = TextEditingController();
  String _selectedModel = 'claude-haiku-4-5-20251001';
  String? _testStatus;
  bool _audioEnabled = true;
  bool _sfxEnabled = true;
  bool _isTesting = false;

  static const Map<AiProvider, List<String>> _providerModels = {
    AiProvider.onDevice: ['gemma-4-E2B-it'],
    AiProvider.claude: [
      'claude-haiku-4-5-20251001',
      'claude-sonnet-4-6',
      'claude-opus-4-6',
    ],
    AiProvider.openai: [
      'gpt-4o-mini',
      'gpt-4o',
    ],
    AiProvider.gemini: [
      'gemini-2.0-flash',
      'gemini-1.5-pro',
    ],
    AiProvider.moonshot: [
      'moonshot-v1-8k',
      'moonshot-v1-32k',
    ],
    AiProvider.custom: [
      'custom-model',
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _customUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final providerName = prefs.getString('ai_provider') ?? 'onDevice';
    final provider = AiProvider.values.firstWhere(
      (p) => p.name == providerName,
      orElse: () => AiProvider.onDevice,
    );
    final apiKey = prefs.getString('ai_api_key_${provider.name}') ?? '';
    final customUrl = prefs.getString('ai_custom_url') ?? '';
    final modelsForProvider = _modelsForProvider(provider);
    final savedModel = prefs.getString('ai_model_${provider.name}') ?? '';
    final model = modelsForProvider.contains(savedModel)
        ? savedModel
        : modelsForProvider.first;
    final audioEnabled = prefs.getBool('audio_enabled') ?? true;
    final sfxEnabled = prefs.getBool('sfx_enabled') ?? true;

    if (mounted) {
      setState(() {
        _selectedProvider = provider;
        _apiKeyController.text = apiKey;
        _customUrlController.text = customUrl;
        _selectedModel = model;
        _audioEnabled = audioEnabled;
        _sfxEnabled = sfxEnabled;
      });
    }
  }

  Future<void> _saveProviderSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ai_provider', _selectedProvider.name);
    await prefs.setString(
        'ai_api_key_${_selectedProvider.name}', _apiKeyController.text);
    await prefs.setString(
        'ai_model_${_selectedProvider.name}', _selectedModel);
    await prefs.setString('ai_custom_url', _customUrlController.text);
  }

  List<String> _modelsForProvider(AiProvider provider) {
    return _providerModels[provider] ?? ['default'];
  }

  Future<void> _testConnection() async {
    if (_selectedProvider == AiProvider.onDevice) {
      setState(() => _testStatus = 'On-device model active ✓');
      return;
    }

    if (_apiKeyController.text.trim().isEmpty) {
      setState(() => _testStatus = 'Enter an API key first');
      return;
    }

    setState(() {
      _isTesting = true;
      _testStatus = 'TESTING...';
    });

    try {
      await AiChatService.instance.testConnection(
        _selectedProvider,
        _apiKeyController.text.trim(),
        _selectedModel,
        _customUrlController.text.trim(),
      );
      if (mounted) {
        setState(() {
          _testStatus = 'CONNECTED ✓';
          _isTesting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testStatus = 'FAILED ✗';
          _isTesting = false;
        });
      }
    }
  }

  Future<void> _confirmClearArchive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Sessions'),
        content: const Text(
          'This will permanently delete all archived investigation sessions. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: Color(0xFF9CA3AF)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'DELETE ALL',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await SessionArchiveService.instance.clearAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Archive cleared',
              style: TextStyle(color: Color(0xFFE2E8F0)),
            ),
            backgroundColor: Color(0xFF1F2937),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteModel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete AI Model Cache'),
        content: const Text(
          'This will delete the on-device Gemma model (~2.6GB). You will need to download it again before using on-device AI.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: Color(0xFF9CA3AF)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'DELETE MODEL',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ModelDownloadService.instance.deleteModel();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const ModelDownloadScreen()),
          (route) => false,
        );
      }
    }
  }

  Color _testStatusColor() {
    if (_testStatus == null) return const Color(0xFF6B21A8);
    if (_testStatus!.contains('✓') || _testStatus!.contains('active')) {
      return const Color(0xFF065F46);
    }
    if (_testStatus!.contains('✗') || _testStatus!.contains('FAILED')) {
      return Colors.redAccent;
    }
    return const Color(0xFF6B21A8);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF6B7280)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'SETTINGS',
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 14,
            letterSpacing: 4,
            color: Color(0xFF9CA3AF),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const _SectionHeader('AI PROVIDER (ADVANCED)'),
            const SizedBox(height: 8),

            // Provider selector
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0F0F1A),
                border: Border.all(color: const Color(0xFF1F2937)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListTile(
                title: const Text(
                  'Provider',
                  style: TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 13,
                  ),
                ),
                trailing: DropdownButton<AiProvider>(
                  value: _selectedProvider,
                  dropdownColor: const Color(0xFF0F0F1A),
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 14,
                  ),
                  items: AiProvider.values
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.displayName),
                          ))
                      .toList(),
                  onChanged: (p) async {
                    if (p == null) return;
                    final models = _modelsForProvider(p);
                    final prefs = await SharedPreferences.getInstance();
                    final savedModel =
                        prefs.getString('ai_model_${p.name}') ?? '';
                    final model =
                        models.contains(savedModel) ? savedModel : models.first;
                    final savedKey =
                        prefs.getString('ai_api_key_${p.name}') ?? '';
                    setState(() {
                      _selectedProvider = p;
                      _selectedModel = model;
                      _apiKeyController.text = savedKey;
                      _testStatus = null;
                    });
                    await _saveProviderSettings();
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),

            // API Key field (hidden for onDevice)
            if (_selectedProvider != AiProvider.onDevice)
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0F1A),
                  border: Border.all(color: const Color(0xFF1F2937)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  title: Text(
                    _selectedProvider.keyLabel,
                    style: const TextStyle(
                      color: Color(0xFF9CA3AF),
                      fontSize: 13,
                    ),
                  ),
                  subtitle: TextField(
                    controller: _apiKeyController,
                    obscureText: true,
                    style: const TextStyle(
                      color: Color(0xFFE2E8F0),
                      fontSize: 13,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Paste API key',
                      hintStyle: TextStyle(color: Color(0xFF374151)),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.only(top: 4, bottom: 8),
                    ),
                    onChanged: (v) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString(
                          'ai_api_key_${_selectedProvider.name}', v);
                    },
                  ),
                ),
              ),

            if (_selectedProvider != AiProvider.onDevice)
              const SizedBox(height: 8),

            // Model selector
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0F0F1A),
                border: Border.all(color: const Color(0xFF1F2937)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListTile(
                title: const Text(
                  'Model',
                  style: TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 13,
                  ),
                ),
                trailing: DropdownButton<String>(
                  value: _selectedModel,
                  dropdownColor: const Color(0xFF0F0F1A),
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 13,
                  ),
                  items: _modelsForProvider(_selectedProvider)
                      .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(m),
                          ))
                      .toList(),
                  onChanged: (m) async {
                    if (m == null) return;
                    setState(() => _selectedModel = m);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString(
                        'ai_model_${_selectedProvider.name}', m);
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Custom URL field (only for custom provider)
            if (_selectedProvider == AiProvider.custom) ...[
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0F1A),
                  border: Border.all(color: const Color(0xFF1F2937)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  title: const Text(
                    'Base URL',
                    style: TextStyle(
                      color: Color(0xFF9CA3AF),
                      fontSize: 13,
                    ),
                  ),
                  subtitle: TextField(
                    controller: _customUrlController,
                    style: const TextStyle(
                      color: Color(0xFFE2E8F0),
                      fontSize: 13,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'https://...',
                      hintStyle: TextStyle(color: Color(0xFF374151)),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.only(top: 4, bottom: 8),
                    ),
                    onChanged: (v) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('ai_custom_url', v);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Test connection button
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _isTesting ? null : _testConnection,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: _testStatusColor()),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    _testStatus ?? 'TEST CONNECTION',
                    style: TextStyle(
                      color: _testStatusColor(),
                      letterSpacing: 2,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),

            const Divider(color: Color(0xFF1F2937)),
            const SizedBox(height: 8),
            const _SectionHeader('AUDIO'),
            const SizedBox(height: 8),

            SwitchListTile(
              title: const Text(
                'Ambient Audio',
                style: TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 14,
                ),
              ),
              subtitle: const Text(
                'Atmospheric soundscape during sessions',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 12,
                ),
              ),
              value: _audioEnabled,
              activeColor: const Color(0xFF6B21A8),
              tileColor: Colors.transparent,
              onChanged: (v) async {
                setState(() => _audioEnabled = v);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('audio_enabled', v);
                AudioService.instance.setEnabled(v);
              },
            ),

            SwitchListTile(
              title: const Text(
                'Anomaly Sound Effects',
                style: TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 14,
                ),
              ),
              subtitle: const Text(
                'Stinger sounds on sensor anomalies',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 12,
                ),
              ),
              value: _sfxEnabled,
              activeColor: const Color(0xFF6B21A8),
              tileColor: Colors.transparent,
              onChanged: (v) async {
                setState(() => _sfxEnabled = v);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('sfx_enabled', v);
                AudioService.instance.setSfxEnabled(v);
              },
            ),

            const Divider(color: Color(0xFF1F2937)),
            const SizedBox(height: 8),
            const _SectionHeader('DATA'),
            const SizedBox(height: 8),

            ListTile(
              title: const Text(
                'Clear All Sessions',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 14,
                ),
              ),
              subtitle: const Text(
                'Permanently delete all archived investigations',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 12,
                ),
              ),
              leading: const Icon(
                Icons.delete_sweep_outlined,
                color: Colors.redAccent,
                size: 20,
              ),
              onTap: _confirmClearArchive,
            ),

            ListTile(
              title: const Text(
                'Delete AI Model Cache',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 14,
                ),
              ),
              subtitle: const Text(
                'Remove on-device Gemma model (~2.6GB)',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 12,
                ),
              ),
              leading: const Icon(
                Icons.memory_outlined,
                color: Colors.redAccent,
                size: 20,
              ),
              onTap: _confirmDeleteModel,
            ),

            const Divider(color: Color(0xFF1F2937)),
            const SizedBox(height: 8),
            const _SectionHeader('ABOUT'),
            const SizedBox(height: 8),

            ListTile(
              title: const Text(
                'Version',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 14,
                ),
              ),
              trailing: const Text(
                '1.0.0',
                style: TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: 13,
                ),
              ),
            ),

            ListTile(
              title: const Text(
                'On-device AI',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 14,
                ),
              ),
              trailing: const Text(
                'Gemma 4 E2B (LiteRT-LM)',
                style: TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: 12,
                ),
              ),
            ),

            ListTile(
              title: const Text(
                'Cloud AI Support',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 14,
                ),
              ),
              trailing: const Text(
                'Claude · GPT-4o · Gemini',
                style: TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: 12,
                ),
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4, top: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: 3,
          color: Color(0xFF4B5563),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}