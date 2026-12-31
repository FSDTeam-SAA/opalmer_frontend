import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/core/widgets/pressable_card.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tip_detail_screen.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/models/learning_tip.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/resource_post_form.dart';

/// Teachers, school administrators and admins may add Learning Tips;
/// parents and students only read them.
bool canAddParentResources(UserModel? user) {
  if (user == null) return false;
  final role = user.role.toLowerCase();
  if (role == 'admin' || role == 'administrator') return true;
  return (user.type ?? '').toLowerCase() == 'teacher';
}

bool _canManageTip(UserModel? user, LearningTip tip) {
  if (user == null) return false;
  final role = user.role.toLowerCase();
  if (role == 'admin' || role == 'administrator') return true;
  return canAddParentResources(user) && tip.authorId == user.id;
}

class LearningTipsScreen extends ConsumerStatefulWidget {
  const LearningTipsScreen({super.key});

  @override
  ConsumerState<LearningTipsScreen> createState() => _LearningTipsScreenState();
}

class _LearningTipsScreenState extends ConsumerState<LearningTipsScreen> {
  List<LearningTip> _tips = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTips();
  }

  Future<void> _loadTips() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final user = ref.read(authStateProvider);
      final service = ref.read(resourceContentServiceProvider);
      final List<Map<String, dynamic>> rows;
      // Staff and students read their own school's tips; parents read the
      // tips of every school their children attend.
      if (canAddParentResources(user) || user?.type == 'student') {
        final schoolId = user?.schoolId ?? '';
        rows = schoolId.isEmpty
            ? const []
            : await service.fetchSchoolLearningTips(schoolId);
      } else {
        rows = await service.fetchParentLearningTips();
      }
      if (mounted) {
        setState(() => _tips = rows.map(LearningTip.fromJson).toList());
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = ApiClient.errorMessage(
            e,
            fallback: 'Could not load learning tips.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addTip() async {
    final service = ref.read(resourceContentServiceProvider);
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ResourcePostFormScreen(
          heading: 'Add Learning Tip',
          onSubmit: (draft) => service.createLearningTip(draft),
        ),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Learning tip shared with families.')),
      );
      _loadTips();
    }
  }

  Future<void> _openTip(LearningTip tip) async {
    final user = ref.read(authStateProvider);
    final service = ref.read(resourceContentServiceProvider);
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => LearningTipDetailScreen(
          tip: tip,
          onDelete: _canManageTip(user, tip) && tip.id.isNotEmpty
              ? () => service.deleteLearningTip(tip.id)
              : null,
        ),
      ),
    );
    if (deleted == true && mounted) _loadTips();
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = canAddParentResources(ref.watch(authStateProvider));
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              key: const Key('learning-tips-add'),
              heroTag: 'learning-tips-add',
              backgroundColor: AppColors.primaryMid,
              foregroundColor: Colors.white,
              onPressed: _addTip,
              icon: const Icon(Icons.add),
              label: const Text('Add Learning Tip'),
            )
          : null,
      body: ResponsiveBody(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: AppPageHeader(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFF871DAD),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        "Learning Tips",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF222222),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _body(canAdd)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(bool canAdd) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return _Message(
        icon: Icons.error_outline,
        text: _error!,
        action: OutlinedButton(
          onPressed: _loadTips,
          child: const Text('Retry'),
        ),
      );
    }
    if (_tips.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadTips,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 80),
            _Message(
              icon: Icons.lightbulb_outline,
              text: canAdd
                  ? 'No learning tips yet. Tap + to share one with families.'
                  : 'No learning tips available yet.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadTips,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        itemCount: _tips.length,
        itemBuilder: (context, index) {
          final tip = _tips[index];
          return _TipTile(tip: tip, onTap: () => _openTip(tip));
        },
      ),
    );
  }
}

class _TipTile extends StatelessWidget {
  final LearningTip tip;
  final VoidCallback onTap;
  const _TipTile({required this.tip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final firstImage = tip.imageUrl.isNotEmpty
        ? tip.imageUrl
        : tip.files
                  .where((file) => file.kind == 'image')
                  .map((file) => file.url)
                  .firstOrNull ??
              '';
    return PressableCard(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200, width: 1.5),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: firstImage.isEmpty
                  ? _placeholder()
                  : Image.network(
                      firstImage,
                      width: 76,
                      height: 76,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _placeholder(),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tip.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (tip.date != null)
                        Text(
                          formatDate(tip.date),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      if (tip.hasVideo)
                        const Icon(
                          Icons.play_circle_fill,
                          size: 16,
                          color: Color(0xFFE53935),
                        ),
                      if (tip.files.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.attach_file,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            Text(
                              '${tip.files.length}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
    width: 76,
    height: 76,
    color: const Color(0xFFF3E8F8),
    child: const Icon(Icons.lightbulb_outline, color: AppColors.primaryMid),
  );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.primaryMid),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF666666)),
          ),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    ),
  );
}
