import 'package:opalmer_education/chat/widgets/language_picker.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:material_ui/material_ui.dart';

import 'app_home_button.dart';

class LanguagePreferenceScreen extends StatelessWidget {
  const LanguagePreferenceScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Message language'),
      actions: const [AppHomeButton()],
    ),
    body: const SafeArea(
      child: ResponsiveBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                'Choose the language you read. App menus currently use English.',
              ),
            ),
            Expanded(child: TranslationSettingsPanel()),
          ],
        ),
      ),
    ),
  );
}
