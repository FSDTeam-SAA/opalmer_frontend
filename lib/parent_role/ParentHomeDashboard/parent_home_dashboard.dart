import 'package:opalmer_education/core/responsive/responsive.dart';
import 'dart:convert';
import '../providers/parent_children_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/notification_provider.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/services/secure_storage_service.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import '../widgets/parent_child_overview_card.dart';
import 'package:opalmer_education/core/widgets/dashboard_header.dart';
import 'package:opalmer_education/notification/notification.dart';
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
  bool _isLoadingProfiles = true;
  List<ChildProfile> _profiles = [];
  final ApiClient _apiClient = ApiClient();
  final SecureStorageService _storage = SecureStorageService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserFromStorageIfEmpty();
    _loadProfiles();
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

  Future<void> _loadProfiles({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoadingProfiles = true;
      });
    }
    try {
      String? userData = await _storage.getUserData();
      if (userData != null) {
        final userMap = jsonDecode(userData);
        final parentId = userMap['id'] ?? userMap['_id'];

        final response = await _apiClient.get('/parent/child/parent/$parentId');
        if (response.data['success'] == true) {
          final List childrenList = response.data['data']['children'] ?? [];
          if (mounted) {
            setState(() {
              _profiles = childrenList
                  .map((c) {
                    final child = c['childId'];
                    if (child is! Map) return null;
                    return ChildProfile.fromJson(
                      Map<String, dynamic>.from(child),
                      relationId: c['_id']?.toString(),
                    );
                  })
                  .whereType<ChildProfile>()
                  .toList();
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Failed to load dashboard profiles: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingProfiles = false;
        });
      }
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
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _refresh() async {
    ref.read(parentChildrenRevisionProvider.notifier).state++;
    await _loadProfiles(silent: true);
  }

  void _manageChildren() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChildsProfilesScreen()),
    ).then((_) => _loadProfiles());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(parentChildrenRevisionProvider, (_, _) {
      _loadProfiles(silent: true);
    });
    final user = ref.watch(authStateProvider);
    final children = _profiles
        .where((profile) => (profile.mongoId ?? '').isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──
          DashboardHeader(
            name: _isLoading ? '...' : user?.username ?? 'Parent',
            workspace: 'Parent workspace',
            subtitle: "Grades, behavior and assignments at a glance.",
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
                        const Text(
                          "My Students",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        GestureDetector(
                          onTap: _manageChildren,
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
                    if (_isLoadingProfiles && _profiles.isEmpty)
                      const SizedBox(
                        height: 160,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primaryMid,
                          ),
                        ),
                      )
                    else if (children.isEmpty)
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
                    else
                      ResponsiveWrapGrid(
                        minTileWidth: 360,
                        spacing: 16,
                        runSpacing: 0,
                        children: [
                          for (final profile in children)
                            ParentChildOverviewCard(
                              key: ValueKey(profile.mongoId),
                              childId: profile.mongoId!,
                              childName: profile.name,
                              avatarUrl: profile.imageUrl,
                            ),
                        ],
                      ),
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
