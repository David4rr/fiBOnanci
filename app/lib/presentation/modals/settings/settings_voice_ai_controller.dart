import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter/material.dart';

import '../../../core/native_bridge/security_bridge.dart';
import '../../../core/smart_input/ai_model_discovery_service.dart';
import '../../../core/smart_input/ai_provider_catalog.dart';
import '../../../core/smart_input/gemini_rest_client.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../../l10n/app_localizations.dart';

/// Orchestrates Ask AI credentials, smart API-key provider detection, live encrypted
/// auto-save, and generation-guarded model discovery.
class SettingsVoiceAiController extends ChangeNotifier {
  final TextEditingController apiKeyCtrl, manualModelCtrl, endpointCtrl;
  final VoidCallback onSaveError;

  bool _enabled, _saving = false, _loadingModels = false, _manualMode = false, _disposed = false;
  String _provider, _selectedModel;
  List<AiDiscoveredModel> _detectedModels = const [];
  String? _detectErrorCode, _lastFetchedSig;
  Timer? _debounce;
  int _detectGen = 0;

  SettingsVoiceAiController({required this.onSaveError})
      : _enabled = VoiceAiSettingsStorage.isEnabled,
        _provider = VoiceAiSettingsStorage.provider,
        _selectedModel = _initialModel(),
        apiKeyCtrl = TextEditingController(text: VoiceAiSettingsStorage.apiKey),
        manualModelCtrl = TextEditingController(text: _initialModel()),
        endpointCtrl = TextEditingController(text: VoiceAiSettingsStorage.customEndpoint) {
    if (canDetect(_provider, apiKeyCtrl.text.trim(), endpointCtrl.text.trim())) {
      unawaited(detectModels());
    }
  }

  static String _initialModel() => VoiceAiSettingsStorage.model.isNotEmpty
      ? VoiceAiSettingsStorage.model
      : AiProviderCatalog.byId(VoiceAiSettingsStorage.provider).defaultModel;

  bool get enabled => _enabled;
  bool get saving => _saving;
  bool get loadingModels => _loadingModels;
  bool get manualMode => _manualMode;
  String get provider => _provider;
  String get selectedModel => _selectedModel;
  AiProviderPreset get preset => AiProviderCatalog.byId(_provider);
  List<AiDiscoveredModel> get detectedModels => _detectedModels;
  String? get detectErrorCode => _detectErrorCode;

  void _notify() { if (!_disposed) notifyListeners(); }

  void _clearDetected({String? errorCode, bool resetManual = true}) {
    _detectedModels = const [];
    _loadingModels = false;
    _detectErrorCode = errorCode;
    _lastFetchedSig = null;
    if (resetManual) _manualMode = false;
  }

  bool canDetect(String providerId, String key, String endpoint) =>
      key.isNotEmpty && (!AiProviderCatalog.byId(providerId).requiresCustomEndpoint || AiProviderCatalog.validateCustomEndpointSyntax(endpoint) != null);

  String _effectiveModel(String id, String raw) => raw.trim().isNotEmpty ? raw.trim() : AiProviderCatalog.byId(id).defaultModel;

  String? validationError(AppLocalizations l10n, String id, String key, String model, String endpoint) {
    if (key.trim().isEmpty) return l10n.settingsVoiceAiErrKeyEmpty;
    if (!AiProviderCatalog.isValidModel(_effectiveModel(id, model))) return l10n.settingsVoiceAiErrModelInvalid;
    if (AiProviderCatalog.byId(id).requiresCustomEndpoint && AiProviderCatalog.validateCustomEndpointSyntax(endpoint) == null) {
      return l10n.settingsVoiceAiErrEndpointInvalid;
    }
    return null;
  }

  Future<bool> _persist({required bool enabled, required String provider, required String apiKey, required String model, required String endpoint}) async {
    _saving = true; _notify();
    var ok = false;
    try {
      await VoiceAiSettingsStorage.save(enabled: enabled, provider: provider, apiKey: apiKey, model: model, customEndpoint: endpoint);
      ok = true;
    } on SecurityVaultException catch (e, st) {
      dev.log('Voice AI vault error: ${e.code}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    } on Object catch (e, st) {
      dev.log('Voice AI save failed: ${e.runtimeType}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    }
    _saving = false; _notify();
    if (!ok && !_disposed) onSaveError();
    return ok;
  }

  Future<void> detectModels({bool force = false}) async {
    final providerId = _provider, key = apiKeyCtrl.text.trim(), endpoint = endpointCtrl.text.trim();
    if (!canDetect(providerId, key, endpoint)) return;
    final sig = '$providerId|$key|$endpoint';
    if (!force && sig == _lastFetchedSig && _detectedModels.isNotEmpty) return;
    final gen = ++_detectGen;
    _loadingModels = true; _detectErrorCode = null; _notify();
    try {
      final models = await AiModelDiscoveryService.fetchModels(providerId: providerId, apiKey: key, customEndpoint: endpoint);
      if (_disposed || gen != _detectGen) return;
      final p = AiProviderCatalog.byId(providerId);
      final chosen = models.any((m) => m.id == _selectedModel)
          ? _selectedModel
          : (models.any((m) => m.id == p.defaultModel) ? p.defaultModel : models.first.id);
      _detectedModels = models; _selectedModel = chosen; manualModelCtrl.text = chosen;
      _loadingModels = false; _detectErrorCode = null; _manualMode = false; _lastFetchedSig = sig; _notify();
      await _persist(enabled: _enabled, provider: providerId, apiKey: key, model: chosen, endpoint: endpoint);
    } on AiProviderException catch (e) {
      if (_disposed || gen != _detectGen) return;
      _clearDetected(errorCode: e.code, resetManual: false); _notify();
    } on Object catch (e, st) {
      dev.log('Model discovery unexpected error: ${e.runtimeType}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
      if (_disposed || gen != _detectGen) return;
      _clearDetected(errorCode: 'network_error', resetManual: false); _notify();
    }
  }

  Future<String?> handleToggle(bool next, AppLocalizations l10n) async {
    _debounce?.cancel();
    final key = apiKeyCtrl.text.trim(), endpoint = endpointCtrl.text.trim();
    if (next) {
      final err = validationError(l10n, _provider, key, _selectedModel, endpoint);
      if (err != null) return err;
    }
    if (await _persist(enabled: next, provider: _provider, apiKey: key, model: _selectedModel, endpoint: endpoint)) {
      _enabled = next; _notify();
      if (next && canDetect(_provider, key, endpoint) && _detectedModels.isEmpty) unawaited(detectModels());
    }
    return null;
  }

  Future<void> handleProviderChanged(String? nextId, AppLocalizations l10n) async {
    if (nextId == null || nextId == _provider) return;
    _debounce?.cancel(); _detectGen++;
    final nextModel = AiProviderCatalog.byId(nextId).defaultModel;
    final key = apiKeyCtrl.text.trim(), endpoint = endpointCtrl.text.trim();
    final keepEnabled = _enabled && validationError(l10n, nextId, key, nextModel, endpoint) == null;
    if (!await _persist(enabled: keepEnabled, provider: nextId, apiKey: key, model: nextModel, endpoint: endpoint) || _disposed) return;
    _provider = nextId; _selectedModel = nextModel; manualModelCtrl.text = nextModel; _enabled = keepEnabled;
    _clearDetected(); _notify();
    if (canDetect(nextId, key, endpoint)) unawaited(detectModels(force: true));
  }

  Future<void> handleModelSelected(String modelId) async {
    if (modelId == _selectedModel) return;
    _selectedModel = modelId; manualModelCtrl.text = modelId; _notify();
    await _persist(enabled: _enabled, provider: _provider, apiKey: apiKeyCtrl.text.trim(), model: modelId, endpoint: endpointCtrl.text.trim());
  }

  void onCredentialEdited(AppLocalizations l10n) {
    final key = apiKeyCtrl.text.trim(), endpoint = endpointCtrl.text.trim();
    final detected = AiProviderCatalog.detectProviderFromApiKey(key);
    final keepCustom = _provider == 'custom' && endpoint.isNotEmpty;
    if (detected != null && detected != _provider && !keepCustom) {
      _detectGen++;
      final nextModel = AiProviderCatalog.byId(detected).defaultModel;
      _provider = detected; _selectedModel = nextModel; manualModelCtrl.text = nextModel;
      _clearDetected();
    } else if (!canDetect(_provider, key, endpoint)) {
      _detectGen++; _clearDetected();
    }
    _notify();
    _scheduleSave(l10n, triggerDetect: true);
  }

  void onManualModelEdited(String value, AppLocalizations l10n) { _selectedModel = value.trim(); _notify(); _scheduleSave(l10n); }

  void setManualMode(bool enabled) {
    _manualMode = enabled; _notify();
    if (!enabled && _detectedModels.isEmpty) unawaited(detectModels(force: true));
  }

  void _scheduleSave(AppLocalizations l10n, {bool triggerDetect = false}) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      if (_disposed) return;
      final key = apiKeyCtrl.text.trim(), model = _selectedModel.trim(), endpoint = endpointCtrl.text.trim();
      final nextEnabled = _enabled && validationError(l10n, _provider, key, model, endpoint) == null;
      final safeModel = (model.isEmpty || AiProviderCatalog.isValidModel(model)) ? model : VoiceAiSettingsStorage.model;
      final safeEndpoint = (!preset.requiresCustomEndpoint || endpoint.isEmpty || AiProviderCatalog.validateCustomEndpointSyntax(endpoint) != null) ? endpoint : VoiceAiSettingsStorage.customEndpoint;
      if (await _persist(enabled: nextEnabled, provider: _provider, apiKey: key, model: safeModel, endpoint: safeEndpoint) && !_disposed && nextEnabled != _enabled) {
        _enabled = nextEnabled; _notify();
      }
      if (!_disposed && triggerDetect && canDetect(_provider, key, endpoint)) unawaited(detectModels());
    });
  }

  @override
  void dispose() { _disposed = true; _detectGen++; _debounce?.cancel(); apiKeyCtrl.dispose(); manualModelCtrl.dispose(); endpointCtrl.dispose(); super.dispose(); }
}
