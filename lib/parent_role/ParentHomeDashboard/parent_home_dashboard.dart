import 'package:opalmer_education/library/exemplar_library_screen.dart';
import 'package:opalmer_education/library/library_screen.dart';
import 'package:opalmer_education/library/library_widgets.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'dart:convert';
import '../providers/parent_children_provider.dart';
import '../providers/selected_child_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/notification_provider.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/services/secure_storage_service.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import '../widgets/parent_child_overview_card.dart';
import 'package:opalmer_education/student_role/Work/work_home_sections.dart';
import 'package:opalmer_education/core/widgets/dashboard_header.dart';
import 'package:opalmer_education/notification/notification.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/add_child.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/childs_profiles_screen.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/models/child_profile.dart';

/// Parent home: everything on one screen (client request, Dec 3).
/// Each child card shows grades, behavior, a Message button and an
/// Assignments button. Learning tips moved to the menu to cut clutter.
/// Cards reload in real time when a teacher enters something.
class ParentHomeDashboard extends ConsumerStatefulWidget {
  final VoidCallback? onOpenMenu;
  const ParentHomeDashboard({super.key, this.onOpenMenu});

  @override
  ConsumerState<ParentHomeDashboard> createState() =>
      _ParentHomeDashboardState();
}

class _ParentHomeDashboardState extends ConsumerState<ParentHomeDashboard>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  final SecureStorageService _storage = SecureStorageService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserFromStorageIfEmpty();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Socket events can be missed while the app is in the background, so
  // refresh everything when the parent comes back to the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(parentChildrenRevisionProvider.notifier).state++;
    }
  }

  Future<void> _loadUserFromStorageIfEmpty() async {
    // If the global state is null, try to load it from storage
    if (ref.read(authStateProvider) == null) {
      try {
        final userDataStr = await _storage.getUserData();
        if (userDataStr != null) {
          final map = jsonDecode(userDataStr);
          ref.read(authStateProvider.notifier).state = UserModel.fromJson(map);
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _refresh() async {
    ref.read(parentChildrenRevisionProvider.notifier).state++;
    try {
      await ref.read(linkedChildrenProvider.future);
    } catch (_) {}
  }

  void _manageChildren() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChildsProfilesScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider);
    final childrenAsync = ref.watch(linkedChildrenProvider);
    final children = childrenAsync.valueOrNull ?? const <ChildProfile>[];
    // Home shows the student picked in the top bar (one at a time).
    final selected = ref.watch(selectedChildProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──
          DashboardHeader(
            name: _isLoading ? '...' : user?.username ?? 'Parent',
            workspace: 'Parent workspace',
            subtitle: "Grades, assignments and homework at a glance.",
            onOpenMenu: widget.onOpenMenu,
            unreadCount: ref.watch(unreadNotificationCountProvider),
            onNotifications: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationScreen()),
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryMid,
              onRefresh: _refresh,
              child: ResponsiveBody(
                maxWidth: Responsive.dashboardMaxWidth,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            "My Student",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: children.isEmpty
                              ? () => showLinkStudentDialog(context, ref)
                              : _manageChildren,
                          child: Text(
                            children.isEmpty ? "Add student" : "Manage",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryMid,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (childrenAsync.isLoading && children.isEmpty)
                      const SizedBox(
                        height: 160,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primaryMid,
                          ),
                        ),
                      )
                    else if (childrenAsync.hasError && children.isEmpty)
                      SizedBox(
                        height: 160,
                        child: Center(
                          child: Text(
                            ApiClient.errorMessage(
                              childrenAsync.error!,
                              fallback: 'Could not load your students.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      )
                    else if (children.isEmpty || selected == null)
                      const SizedBox(
                        height: 160,
                        child: Center(
                          child: Text(
                            "No children added yet.\nTap 'Add student' to link your child.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                        ),
                      )
                    else ...[
                      ParentChildOverviewCard(
                        key: ValueKey(selected.mongoId),
                        childId: selected.mongoId!,
                        childName: selected.name,
                        avatarUrl: selected.imageUrl,
                      ),
                      const SizedBox(height: 16),
                      DashboardLinkCard(
                        icon: Icons.local_library_outlined,
                        title: 'Resources',
                        detail:
                            'Videos, worksheets, reading and practice, Pre-K to 12',
                        page: () => const LibraryScreen(),
                      ),
                      const SizedBox(height: 12),
                      DashboardLinkCard(
                        icon: Icons.star_outline,
                        title: 'Exemplar Library',
                        detail: 'See it. Understand it. Achieve it.',
                        page: () => const ExemplarLibraryScreen(),
                      ),
                      const SizedBox(height: 20),
                      // Client: dedicated Assignments and Homework sections
                      // right on the dashboard, for the selected child.
                      const WorkHomeSections(padding: EdgeInsets.zero),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
