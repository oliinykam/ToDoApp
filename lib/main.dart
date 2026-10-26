import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/theme/app_theme.dart';
import 'presentation/blocs/auth/auth_cubit.dart';
import 'presentation/blocs/project/project_cubit.dart';
import 'presentation/blocs/task/task_cubit.dart';
import 'presentation/screens/home/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProfPracTodoApp());
}

class ProfPracTodoApp extends StatelessWidget {
  const ProfPracTodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>(create: (_) => AuthCubit()),
        BlocProvider<ProjectCubit>(create: (_) => ProjectCubit()),
        BlocProvider<TaskCubit>(create: (_) => TaskCubit()),
      ],
      child: MaterialApp(
        title: 'To-Do Planner (Варіант №25)',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        themeMode: ThemeMode.light,
        home: const HomeScreen(),
      ),
    );
  }
}
