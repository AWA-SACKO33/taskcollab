import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:google_fonts/google_fonts.dart';
import '../viewmodels/task_viewmodel.dart';
import '../models/task_model.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  _HomeViewState createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  // Verrou local pour éviter les doubles clics et le va-et-vient en mode collaboratif
  bool _isSyncingSharedTask = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    SchedulerBinding.instance.addPostFrameCallback((_) {
      context.read<TaskViewModel>().loadLocalTasks();
      context.read<TaskViewModel>().loadSharedTasks();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<TaskViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'TaskCollab',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w900,
            color: Colors.indigo[900],
            letterSpacing: 0.5,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.indigo),
            onPressed: () {
              viewModel.loadLocalTasks();
              viewModel.loadSharedTasks();
            },
          )
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.indigo,
          unselectedLabelColor: Colors.grey[500],
          indicatorColor: Colors.indigo,
          indicatorWeight: 3,
          labelStyle: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
          tabs: const [
            Tab(text: "📋 Mes Tâches"),
            Tab(text: "👥 Collaboratif"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLocalTasksTab(viewModel),
          _buildSharedTasksTab(viewModel),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showTaskDialog(context),
        backgroundColor: Colors.indigo,
        elevation: 2,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          "Créer une tâche",
          style: GoogleFonts.inter(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // --- ONGLET TÂCHES LOCALES ---
  Widget _buildLocalTasksTab(TaskViewModel viewModel) {
    if (viewModel.isLoading) return _buildShimmerList();
    if (viewModel.localTasks.isEmpty) {
      return _buildEmptyState(
        Icons.note_alt_outlined,
        "Aucune tâche privée",
        "Créez vos rappels personnels en appuyant sur le bouton +",
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: viewModel.localTasks.length,
      itemBuilder: (context, index) {
        final task = viewModel.localTasks[index];
        return _buildTaskCard(
          title: task.title,
          description: task.description,
          dueDate: task.dueDate,
          isCompleted: task.isCompleted,
          onToggle: () => viewModel.toggleTaskStatus(task),
          onEdit: () => _showTaskDialog(context, task: task),
          onDelete: () => viewModel.deleteTask(task.id!),
          createdBy: null,
          isShared: false,
        );
      },
    );
  }

  // --- ONGLET TÂCHES COLLABORATIVES ---
  Widget _buildSharedTasksTab(TaskViewModel viewModel) {
    if (viewModel.isLoading) return _buildShimmerList();
    if (viewModel.sharedTasks.isEmpty) {
      return _buildEmptyState(
        Icons.cloud_off_rounded,
        "Espace collaboratif vide",
        "Les tâches partagées par l'équipe s'afficheront ici.",
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: viewModel.sharedTasks.length,
      itemBuilder: (context, index) {
        final shared = viewModel.sharedTasks[index];

        // Extraction sécurisée des clés de ton API de tâches partagées
        final String title = shared['title'] ?? shared['name'] ?? 'Sans titre';
        final String description = shared['description'] ??
            shared['desc'] ??
            shared['content'] ??
            shared['details'] ??
            'Pas de description';

        // Résolution de l'état complété (gère les formats booléens ou chaînes de caractères de l'API)
        bool isCompleted = false;
        if (shared['completed'] != null) {
          isCompleted = shared['completed'] == true ||
              shared['completed'].toString() == 'true';
        } else if (shared['isCompleted'] != null) {
          isCompleted = shared['isCompleted'] == true ||
              shared['isCompleted'].toString() == 'true';
        } else if (shared['status'] != null) {
          isCompleted =
              shared['status'] == 'termine' || shared['status'] == 'completed';
        }

        final String createdBy = shared['createdBy'] ??
            shared['author'] ??
            shared['user'] ??
            'Équipe';

        return _buildTaskCard(
          title: title,
          description: description,
          dueDate: null,
          isCompleted: isCompleted,
          onToggle: () async {
            if (_isSyncingSharedTask)
              return; // Bloque si une requête est déjà en cours

            setState(() {
              _isSyncingSharedTask = true;
            });

            try {
              // Exécute la mise à jour sur le serveur
              await viewModel.toggleSharedTask(shared);
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(
                          "Erreur réseau : Impossible de modifier l'état")),
                );
              }
            } finally {
              if (mounted) {
                setState(() {
                  _isSyncingSharedTask = false;
                });
              }
            }
          },
          onEdit: null,
          onDelete: null,
          createdBy: createdBy,
          isShared: true,
        );
      },
    );
  }

  // --- CARTE UNIQUE CORRIGÉE ---
  Widget _buildTaskCard({
    required String title,
    required String description,
    required bool isCompleted,
    required VoidCallback onToggle,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
    DateTime? dueDate,
    String? createdBy,
    bool isShared = false,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Badge d'état cliquable
                _buildStatusChip(
                  isCompleted: isCompleted,
                  onTap: onToggle,
                ),
                const Spacer(),
                // Boutons d'action visibles uniquement pour les tâches locales
                if (onEdit != null && onDelete != null) ...[
                  IconButton(
                    icon: Icon(Icons.edit_note_rounded,
                        color: Colors.blue[600], size: 22),
                    tooltip: "Modifier",
                    onPressed: onEdit,
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded,
                        color: Colors.red[400], size: 22),
                    tooltip: "Supprimer",
                    onPressed: onDelete,
                  ),
                ],
                if (isShared) ...[
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: Icon(Icons.groups_rounded,
                        color: Colors.indigo, size: 22),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            // Titre de la tâche
            Row(
              children: [
                Icon(
                  isShared ? Icons.share_rounded : Icons.person_rounded,
                  size: 16,
                  color: isShared ? Colors.indigo[400] : Colors.grey[500],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isCompleted
                          ? Colors.grey[500]
                          : const Color(0xFF1E293B),
                      decoration:
                          isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Description forcée et corrigée
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.description_rounded,
                    size: 14, color: Colors.grey[500]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    description.isNotEmpty
                        ? description
                        : "Aucune description fournie",
                    style: GoogleFonts.inter(
                      color: Colors.grey[600],
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Informations additionnelles
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (dueDate != null)
                  _buildInfoChip(
                    icon: Icons.calendar_today_rounded,
                    label: DateFormat('dd/MM/yyyy').format(dueDate),
                    color: Colors.grey[100]!,
                    textColor: Colors.grey[700]!,
                  ),
                if (createdBy != null)
                  _buildInfoChip(
                    icon: Icons.person_rounded,
                    label: "Par : $createdBy",
                    color: Colors.indigo[50]!,
                    textColor: Colors.indigo[800]!,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- BADGE D'ÉTAT SÉCURISÉ ---
  Widget _buildStatusChip({
    required bool isCompleted,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isCompleted ? Colors.green[50] : Colors.orange[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isCompleted ? Colors.green[200]! : Colors.orange[200]!,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isCompleted
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 16,
              color: isCompleted ? Colors.green[700] : Colors.orange[700],
            ),
            const SizedBox(width: 6),
            Text(
              isCompleted ? "Terminée" : "En cours",
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isCompleted ? Colors.green[800] : Colors.orange[900],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- PUCE INFO AVEC ICÔNE ---
  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required Color color,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // --- SHIMMER DE CHARGEMENT ---
  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      itemBuilder: (_, __) => Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          height: 90,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.grey[200],
          ),
          child: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                      width: 100,
                      height: 16,
                      child: ColoredBox(color: Colors.white)),
                  SizedBox(height: 8),
                  SizedBox(
                      width: 200,
                      height: 12,
                      child: ColoredBox(color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- ÉTAT VIDE ---
  Widget _buildEmptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- DIALOGUE DE CRÉATION / MODIFICATION ---
  void _showTaskDialog(BuildContext context, {Task? task}) {
    final titleController = TextEditingController(text: task?.title ?? "");
    final descController = TextEditingController(text: task?.description ?? "");
    DateTime selectedDate = task?.dueDate ?? DateTime.now();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          task == null ? "Créer une Tâche" : "Modifier la Tâche",
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: "Titre",
                hintText: "Ex: Finir le rapport",
                border: UnderlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: const InputDecoration(
                labelText: "Description",
                hintText: "Détails de la tâche...",
                border: UnderlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: const Text("Définir l'échéance"),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                side: const BorderSide(color: Colors.indigo),
                foregroundColor: Colors.indigo,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) selectedDate = picked;
              },
            )
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Annuler", style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () async {
              if (titleController.text.isNotEmpty) {
                if (_tabController.index == 1 && task == null) {
                  await context.read<TaskViewModel>().addCollaborativeTask(
                        titleController.text,
                        descController.text,
                        'admin',
                      );
                } else {
                  if (task == null) {
                    context.read<TaskViewModel>().addTask(
                          titleController.text,
                          descController.text,
                          selectedDate,
                        );
                  } else {
                    context.read<TaskViewModel>().updateTaskDetails(
                          task,
                          titleController.text,
                          descController.text,
                          selectedDate,
                        );
                  }
                }
                Navigator.pop(context);
              }
            },
            child: Text(
              "Enregistrer",
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
