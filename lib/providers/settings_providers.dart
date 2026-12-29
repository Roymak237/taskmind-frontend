import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/api_config.dart';
import '../models/app_settings.dart';
import '../repositories/settings_repository.dart';
import 'workflow_providers.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(),
);

class SettingsNotifier extends Notifier<AppSettings> {
  SettingsNotifier();

  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  @override
  AppSettings build() {
    _load();
    return const AppSettings();
  }

  Future<void> _load() async {
    final loaded = await _repository.load();
    state = loaded;
    ApiConfig.setRuntimeOverride(loaded.backendUrl);
    ref.invalidate(apiClientProvider);
  }

  Future<void> update(AppSettings Function(AppSettings current) updater) async {
    state = updater(state);
    ApiConfig.setRuntimeOverride(state.backendUrl);
    await _repository.save(state);
    ref.invalidate(apiClientProvider);
  }

  Future<void> reset() async {
    state = const AppSettings();
    ApiConfig.setRuntimeOverride('');
    await _repository.reset();
    ref.invalidate(apiClientProvider);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
