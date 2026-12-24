import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/start_screens.dart';

void main() {
  testWidgets(
    'ID uses the English title art with its own title line in narrow and wide layouts',
    (tester) async {
      const path = 'assets/art/title/logo_id.webp';
      await tester.runAsync(() => Art.init());
      expect(Art.has(path), isTrue);
      final l10n = L10n.instance;
      expect(L10n.supported['id'], 'Bahasa Indonesia');
      addTearDown(() => l10n.debugSetTables('en', {}));
      l10n.debugSetTables('id', {'app.title': 'Mint & Friends'});
      for (final width in [320.0, 360.0, 412.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(width: width, child: const TitleLogo(width: 300)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final logo = tester.widget<Image>(find.byType(Image));
        expect((logo.image as AssetImage).assetName, path);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
