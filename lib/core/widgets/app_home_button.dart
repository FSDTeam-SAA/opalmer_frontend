import 'package:material_ui/material_ui.dart';
import '../navigation/role_navigation.dart';
import 'app_shell_menu.dart';
import 'whole_word_text.dart';

/// An action in the page's own header, never an extra navigation bar.
///
/// On pages pushed over a role dashboard it also shows a "Menu" action
/// ([AppMenuButton]) so every major section is one tap away from any page.
class AppHomeButton extends StatelessWidget {
  final Color? color;
  const AppHomeButton({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: roleNavigation.changed,
      builder: (context, _, _) {
        if (!roleNavigation.available) {
          return const SizedBox.shrink();
        }
        final home = IconButton(
          tooltip: 'Home',
          onPressed: roleNavigation.goHome,
          color: color,
          icon: const Icon(Icons.home_outlined),
        );
        final route = ModalRoute.of(context);
        // Dashboard tabs already show the bottom bar; pushed pages cover it.
        if (route == null || route == roleNavigation.shellRoute) return home;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppMenuButton(color: color),
            home,
          ],
        );
      },
    );
  }
}

/// Adds the same action to custom page headers while keeping titles flexible.
class AppPageHeader extends StatelessWidget {
  final List<Widget> children;
  final MainAxisAlignment mainAxisAlignment;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisSize mainAxisSize;
  final Color? homeColor;
  const AppPageHeader({
    super.key,
    required this.children,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.mainAxisSize = MainAxisSize.max,
    this.homeColor,
  });

  /// Page titles shrink to fit beside the header icons, so a word such as
  /// "Assessments" never drops its last letter to a second line.
  static Widget _wholeWords(Widget child) {
    if (child is! Flexible) return child;
    final title = child.child;
    if (title is! Text || title.data == null) return child;
    return Flexible(
      key: child.key,
      flex: child.flex,
      fit: child.fit,
      child: WholeWordText(
        title.data!,
        key: title.key,
        style: title.style,
        textAlign: title.textAlign,
        maxLines: title.data!.trim().contains(' ') ? title.maxLines ?? 2 : 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: roleNavigation.changed,
      builder: (_, _, _) {
        final show = roleNavigation.available;
        final items = children.map(_wholeWords).toList();
        if (show) {
          if (!items.any((w) => w is Flexible || w is Spacer)) {
            final index = items.indexWhere((w) => w is Text || w is Row);
            if (index >= 0) {
              final title = items[index];
              items[index] = _wholeWords(
                Expanded(
                  child: title is Row
                      ? Row(
                          children: title.children
                              .map(
                                (w) => w is Text
                                    ? _wholeWords(Flexible(child: w))
                                    : w,
                              )
                              .toList(),
                        )
                      : title,
                ),
              );
            } else {
              items.add(const Spacer());
            }
          }
          items.add(AppHomeButton(color: homeColor));
        }
        return Row(
          mainAxisAlignment: mainAxisAlignment,
          crossAxisAlignment: crossAxisAlignment,
          mainAxisSize: mainAxisSize,
          children: items,
        );
      },
    );
  }
}
