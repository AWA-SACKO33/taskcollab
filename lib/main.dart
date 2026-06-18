import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'viewmodels/task_viewmodel.dart';
import 'views/login_view.dart'; // Importation de la vue de connexion

void main() {
  runApp(
    MultiProvider(
      providers: [
        // On injecte le ViewModel pour qu'il soit accessible partout dans l'application
        ChangeNotifierProvider(create: (_) => TaskViewModel()),
      ],
      child: MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TaskCollab Exam',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.indigo,
        useMaterial3: true,
      ),
      // L'application s'ouvre sur la page de connexion
      home: LoginView(),
    );
  }
}
