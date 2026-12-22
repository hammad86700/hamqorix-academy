import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'db.dart';

final dbProvider = Provider<AppDb>((ref) => AppDb());
final sessionProvider = StateProvider<DbRow?>((ref) => null);
final refreshProvider = StateProvider<int>((ref) => 0);
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

void bumpRefresh(WidgetRef ref) => ref.read(refreshProvider.notifier).state++;
