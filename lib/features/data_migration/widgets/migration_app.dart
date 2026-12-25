import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:ikuyo_finance/core/theme/cubit/theme_cubit.dart';
import 'package:ikuyo_finance/features/security/cubit/security_cubit.dart';

/// Aplikasi selama data belum siap: tanpa router, bloc, dan database. Kunci
/// aplikasi tetap berlaku karena layar ini menampilkan nominal.
class MigrationApp extends StatelessWidget {
  final ThemeCubit theme;
  final SecurityCubit security;
  final Widget home;
  final TransitionBuilder lock;

  const MigrationApp({
    super.key,
    required this.theme,
    required this.security,
    required this.home,
    required this.lock,
  });

  @override
  Widget build(BuildContext context) {
    // * .value: cubit milik DI dan dipakai lagi oleh aplikasi penuh
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: theme),
        BlocProvider.value(value: security),
      ],
      child: BlocBuilder<ThemeCubit, ThemeState>(
        builder: (context, state) => MaterialApp(
          title: 'Ikuyo Finance',
          theme: state.lightTheme,
          darkTheme: state.darkTheme,
          themeMode: state.themeMode,
          localizationsDelegates: context.localizationDelegates,
          supportedLocales: context.supportedLocales,
          locale: context.locale,
          builder: lock,
          home: home,
        ),
      ),
    );
  }
}
