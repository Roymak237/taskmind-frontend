import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'workflow_providers.dart';
import '../repositories/command_repository.dart';

final commandRepositoryProvider = Provider<CommandRepository>(
  (ref) => CommandRepository(ref.watch(apiClientProvider)),
);