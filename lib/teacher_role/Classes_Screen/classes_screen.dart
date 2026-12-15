import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/widgets/app_back_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/teacher_provider.dart';
import '../../notification/notification.dart';
import 'add_class.dart';
import 'widgets/teacher_class_card.dart';

class ClassesScreen extends ConsumerStatefulWidget {
  const ClassesScreen({super.key});

  @override
  ConsumerState<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends ConsumerState<ClassesScreen> {
  final List<Color> _cardColors = [
    const Color(0xFF4AA678), // Green
    const Color(0xFFFEBD43), // Yellow
    const Color(0xFF3F99B4), // Blue
  ];

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(teacherClassesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header
            Stack(
              children: [
                const ResponsiveHeaderImage(
                  asset: 'assets/images/Home_dashboard_header.png',
                  aspectRatio: 860 / 372,
                  maxHeight: 200,
                ),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.gutter(
                        context,
                        maxWidth: Responsive.dashboardMaxWidth,
                        base: 24,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        AppPageHeader(
                          homeColor: Colors.white,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const AppBackButton(),
                            const Expanded(
                              child: Text(
                                "Class Status",
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const NotificationScreen(),
                                  ),
                                );
                              },
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Image.asset(
                                    'assets/images/home_dashboard/notification.png',
                                    width: 24,
                                    height: 24,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Main Content Area
            Transform.translate(
              offset: const Offset(0, -10),
              child: ResponsiveBody(
                maxWidth: Responsive.dashboardMaxWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: classesAsync.when(
                    data: (classes) {
                      if (classes.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.only(top: 100),
                            child: Text("No classes found."),
                          ),
                        );
                      }
                      return ResponsiveWrapGrid(
                        minTileWidth: 340,
                        runSpacing: 0,
                        children: List.generate(classes.length, (index) {
                          final cls = classes[index];
                          return TeacherClassCard(
                            classData: cls,
                            color: _cardColors[index % _cardColors.length],
                          );
                        }),
                      );
                    },
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 100),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (err, stack) => Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 100),
                        child: Text("Error loading classes: $err"),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 100), // padding for bottom nav
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(
          bottom: 80.0,
        ), // Extra padding for bottom navigation
        child: FloatingActionButton.extended(
          tooltip: 'Create class',
          backgroundColor: const Color(0xFF871DAD),
          foregroundColor: Colors.white,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddClassScreen()),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Create class'),
        ),
      ),
    );
  }
}
