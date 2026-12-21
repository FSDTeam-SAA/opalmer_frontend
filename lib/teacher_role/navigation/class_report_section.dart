import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/models/teacher_class_model.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../teacher_tools_api.dart';

/// Columns and rows of the class report, whatever shape the server used:
/// columns as strings or `{key, label}`; rows as maps or lists.
class ClassReportTable {
  final List<String> labels;
  final List<List<String>> rows;
  const ClassReportTable(this.labels, this.rows);

  factory ClassReportTable.fromJson(Map<String, dynamic> data) {
    final rawColumns = data['columns'] as List? ?? const [];
    final keys = <String>[];
    final labels = <String>[];
    for (final column in rawColumns) {
      if (column is Map) {
        final key = '${column['key'] ?? column['id'] ?? column['label']}';
        keys.add(key);
        labels.add('${column['label'] ?? column['title'] ?? key}');
      } else {
        keys.add('$column');
        labels.add('$column');
      }
    }
    final rawRows = data['rows'] as List? ?? const [];
    if (labels.isEmpty && rawRows.isNotEmpty && rawRows.first is Map) {
      for (final key in (rawRows.first as Map).keys) {
        keys.add('$key');
        labels.add('$key');
      }
    }
    String cell(Object? value) {
      if (value == null) return '–';
      if (value is num) {
        return value == value.roundToDouble()
            ? '${value.toInt()}'
            : value.toStringAsFixed(1);
      }
      if (value is Map) return '${value['value'] ?? value['label'] ?? ''}';
      return '$value';
    }

    final rows = rawRows.map<List<String>>((row) {
      if (row is List) return row.map(cell).toList();
      if (row is Map) {
        return [
          for (var i = 0; i < keys.length; i++)
            cell(row.containsKey(keys[i]) ? row[keys[i]] : row[labels[i]]),
        ];
      }
      return [cell(row)];
    }).toList();
    return ClassReportTable(labels, rows);
  }
}

/// Reports & Data: per-student table plus an "Export CSV" button that saves
/// `GET /teacher-tools/reports/class/:classId?format=csv` to the device.
class ClassReportSection extends ConsumerStatefulWidget {
  final TeacherClassModel classData;
  const ClassReportSection({super.key, required this.classData});

  @override
  ConsumerState<ClassReportSection> createState() => _ClassReportSectionState();
}

class _ClassReportSectionState extends ConsumerState<ClassReportSection> {
  bool _exporting = false;

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final cls = widget.classData;
      final file = await ref
          .read(teacherToolsApiProvider)
          .downloadClassReportCsv(
            cls.id,
            label: '${cls.subject}_Grade${cls.grade}${cls.section ?? ''}',
          );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text('Report saved to ${file.path}'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () async {
              final result = await OpenFilex.open(file.path);
              if (result.type != ResultType.done) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'No app can open CSV files here. The file is at ${file.path}',
                    ),
                  ),
                );
              }
            },
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(
              error,
              fallback: 'Unable to export the report. Please retry.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(classReportProvider(widget.classData.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Students',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              FilledButton.icon(
                key: const ValueKey('report-export-csv'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryMid,
                ),
                onPressed: _exporting ? null : _export,
                icon: _exporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: const Text('Export CSV'),
              ),
            ],
          ),
        ),
        reportAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
          error: (error, _) => TextButton(
            onPressed: () =>
                ref.invalidate(classReportProvider(widget.classData.id)),
            child: Text(
              '${ApiClient.errorMessage(error, fallback: 'Unable to load the student report.')} Retry',
              textAlign: TextAlign.center,
            ),
          ),
          data: (data) {
            final table = ClassReportTable.fromJson(data);
            if (table.rows.isEmpty || table.labels.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No student data for this class yet.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              );
            }
            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE7E2EC)),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: const WidgetStatePropertyAll(
                    AppColors.primaryVeryLight,
                  ),
                  columnSpacing: 20,
                  columns: [
                    for (final label in table.labels)
                      DataColumn(
                        label: Text(
                          label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                  rows: [
                    for (final row in table.rows)
                      DataRow(
                        cells: [
                          for (var i = 0; i < table.labels.length; i++)
                            DataCell(Text(i < row.length ? row[i] : '–')),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
