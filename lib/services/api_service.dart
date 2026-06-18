import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // CORRECTION : On remplace 10.0.2.2 par localhost pour le navigateur Web
  static const String baseUrl = 'http://localhost:8080/api';

  // 🔑 Méthode de connexion
  static Future<bool> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"username": username, "password": password}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Erreur lors du login: $e");
      return false; // Renvoie faux si le serveur ne répond pas ou est éteint
    }
  }

  // 📥 Récupération des tâches collaboratives du serveur Spring Boot
  static Future<List<dynamic>> fetchSharedTasks() async {
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/collaborative/tasks'));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception("Échec du chargement des tâches");
      }
    } catch (e) {
      throw Exception("Erreur serveur : $e");
    }
  }

  // 📤 Envoi d'une nouvelle tâche collaborative à Spring Boot / MySQL
  static Future<bool> addSharedTask(
      String title, String description, String createdBy) async {
    try {
      final response = await http.post(
        Uri.parse(
            '$baseUrl/collaborative/tasks'), // Même route que le GET mais en POST
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "title": title,
          "description": description,
          "createdBy": createdBy,
          "completed": false, // Par défaut une tâche créée est en cours
        }),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print("Erreur lors de la création de la tâche partagée: $e");
      return false;
    }
  }

  // 🔄 Modifier l'état d'une tâche collaborative sur Spring Boot (PUT)
  static Future<bool> toggleSharedTaskStatus(int id, bool newStatus) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/collaborative/tasks/$id'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "completed": newStatus,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Erreur lors de la mise à jour de la tâche partagée: $e");
      return false;
    }
  }
}
