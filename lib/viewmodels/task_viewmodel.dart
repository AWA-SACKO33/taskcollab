import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../services/database_service.dart';
import '../services/api_service.dart';

class TaskViewModel extends ChangeNotifier {
  List<Task> _localTasks = [];
  List<dynamic> _sharedTasks = [];
  bool _isLoading = false;

  List<Task> get localTasks => _localTasks;
  List<dynamic> get sharedTasks => _sharedTasks;
  bool get isLoading => _isLoading;

  // --- AUTHENTIFICATION ---
  Future<bool> loginUser(String username, String password) async {
    _isLoading = true;
    notifyListeners();

    bool success = await ApiService.login(username, password);

    _isLoading = false;
    notifyListeners();
    return success;
  }

  // --- ACTIONS LOGIQUE LOCALE (Adaptée pour Chrome & Mobile) ---
  Future<void> loadLocalTasks() async {
    _isLoading = true;
    notifyListeners();

    try {
      _localTasks = await DatabaseService.instance.fetchAll();
    } catch (e) {
      print("Mode Web détecté : Lecture depuis la mémoire.");
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addTask(
      String title, String description, DateTime dueDate) async {
    final newTask = Task(
        id: _localTasks.length + 1,
        title: title,
        description: description,
        dueDate: dueDate);

    try {
      await DatabaseService.instance.insert(newTask);
      await loadLocalTasks();
    } catch (e) {
      print("Mode Web détecté : Ajout de la tâche en mémoire vive.");
      _localTasks.add(newTask);
      notifyListeners();
    }
  }

  Future<void> toggleTaskStatus(Task task) async {
    final updatedTask = task.copyWith(isCompleted: !task.isCompleted);

    try {
      await DatabaseService.instance.update(updatedTask);
      await loadLocalTasks();
    } catch (e) {
      final index = _localTasks.indexWhere((t) => t.id == task.id);
      if (index != -1) {
        _localTasks[index] = updatedTask;
        notifyListeners();
      }
    }
  }

  Future<void> updateTaskDetails(
      Task task, String newTitle, String newDesc, DateTime newDate) async {
    final updatedTask =
        task.copyWith(title: newTitle, description: newDesc, dueDate: newDate);

    try {
      await DatabaseService.instance.update(updatedTask);
      await loadLocalTasks();
    } catch (e) {
      final index = _localTasks.indexWhere((t) => t.id == task.id);
      if (index != -1) {
        _localTasks[index] = updatedTask;
        notifyListeners();
      }
    }
  }

  Future<void> deleteTask(int id) async {
    try {
      await DatabaseService.instance.delete(id);
      await loadLocalTasks();
    } catch (e) {
      _localTasks.removeWhere((task) => task.id == id);
      notifyListeners();
    }
  }

  // --- ACTIONS COLLABORATIVES (Données Spring Boot / MySQL) ---

  Future<void> loadSharedTasks() async {
    _isLoading = true;
    notifyListeners();
    try {
      _sharedTasks = await ApiService.fetchSharedTasks();
    } catch (e) {
      _sharedTasks = [];
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> addCollaborativeTask(
      String title, String description, String username) async {
    _isLoading = true;
    notifyListeners();

    bool success = await ApiService.addSharedTask(title, description, username);

    if (success) {
      await loadSharedTasks();
    }

    _isLoading = false;
    notifyListeners();
    return success;
  }

  // 🔄 Inverser l'état d'une tâche collaborative et envoyer à Spring Boot
  Future<void> toggleSharedTask(Map<String, dynamic> sharedTask) async {
    final int? id = sharedTask['id'];
    if (id == null) return;

    final bool currentStatus =
        sharedTask['completed'] ?? sharedTask['isCompleted'] ?? false;
    final bool nextStatus = !currentStatus;

    // Changement visuel immédiat (Optimistic UI)
    sharedTask['completed'] = nextStatus;
    sharedTask['isCompleted'] = nextStatus;
    notifyListeners();

    // Envoi au serveur Spring Boot
    bool success = await ApiService.toggleSharedTaskStatus(id, nextStatus);

    if (!success) {
      // Retour à l'ancien état si échec de la requête
      sharedTask['completed'] = currentStatus;
      sharedTask['isCompleted'] = currentStatus;
      notifyListeners();
    }
  }
}
