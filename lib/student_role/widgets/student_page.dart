import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/app_back_button.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';

/// Header used by student pages. The back action hides itself when the page
/// is a bottom-navigation tab, so the same page works pushed or as a tab.
PreferredSizeWidget studentAppBar(String title) => AppBar(
  actions: const [AppHomeButton()],
  backgroundColor: Colors.white,
  surfaceTintColor: Colors.white,
  elevation: 0,
  automaticallyImplyLeading: false,
  titleSpacing: 16,
  title: Row(
    children: [
      const AppBackButton(color: AppColors.textPrimary),
      Expanded(
        child: Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ],
  ),
);

/// Scrollable empty / error state that still allows pull-to-refresh.
class StudentStateMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final VoidCallback? onRetry;
  const StudentStateMessage({
    super.key,
    required this.icon,
    required this.message,
    this.onRetry,
  });

  factory StudentStateMessage.error(
    Object error, {
    required String fallback,
    VoidCallback? onRetry,
  }) => StudentStateMessage(
    icon: Icons.error_outline,
    message: ApiClient.errorMessage(error, fallback: fallback),
    onRetry: onRetry,
  );

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 80),
      children: [
        Icon(icon, size: 52, color: Colors.grey.shade400),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton(onPressed: onRetry, child: const Text('Retry')),
          ),
        ],
      ],
    );
  }
}

String studentDate(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}
