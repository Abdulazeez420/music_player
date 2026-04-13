import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/constants/app_colors.dart';
import 'features/audio_player/presentation/bloc/audio_player_bloc.dart';
import 'features/audio_player/presentation/cubit/library_cubit.dart';
import 'features/audio_player/presentation/pages/main_scaffold.dart';
import 'injection_container.dart';

class SungsSpotApp extends StatelessWidget {
  const SungsSpotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>(
          create: (_) => sl<AudioPlayerBloc>(),
        ),
        BlocProvider<LibraryCubit>(
          create: (_) => sl<LibraryCubit>()..loadLibrary(),
        ),
      ],
      child: MaterialApp(
        title:          'Sungs Spot',
        debugShowCheckedModeBanner: false,
        themeMode:      ThemeMode.dark,
        darkTheme:      _buildDarkTheme(),
        home:           const MainScaffold(),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      useMaterial3:       true,
      brightness:         Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary:   AppColors.neonGreen,
        secondary: AppColors.neonGreen,
        surface:   AppColors.surface,
        error:     AppColors.error,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor:    AppColors.background,
        indicatorColor:     AppColors.neonGreen.withOpacity(0.15),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
                color: AppColors.neonGreen, fontWeight: FontWeight.w700);
          }
          return const TextStyle(color: AppColors.onSurfaceDim);
        }),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.onSurface,
        elevation:       0,
      ),
      iconTheme: const IconThemeData(color: AppColors.onSurfaceMid),
      fontFamily: 'Roboto',
    );
  }
}
