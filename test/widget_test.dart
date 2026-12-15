import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/database_provider.dart';
import 'package:reddy_music/main.dart';

void main() {
  testWidgets(
    'Muestra NavigationBar moderna (Inicio, Buscar, Biblioteca, Favoritos) y abre Ajustes',
    (WidgetTester tester) async {
      final testDb = AppDatabase(NativeDatabase.memory());

      tester.view.physicalSize = const Size(420, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(testDb)],
          child: const ReddyMusicApp(),
        ),
      );
      await tester.pumpAndSettle();

      // En móvil se muestra barra inferior con 4 secciones principales.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Inicio'), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
      expect(find.text('Biblioteca'), findsOneWidget);
      expect(find.text('Favoritos'), findsOneWidget);

      // Abrimos Ajustes desde el acceso superior y verificamos carpetas.
      await tester.tap(find.byIcon(Icons.settings_outlined).first);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Carpetas de música'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Carpetas de música'), findsOneWidget);
      expect(find.text('Agregar carpeta'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await testDb.close();
    },
  );

  testWidgets(
    'Muestra NavigationRail en pantalla ancha de escritorio (Windows)',
    (WidgetTester tester) async {
      final testDb = AppDatabase(NativeDatabase.memory());

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(testDb)],
          child: const ReddyMusicApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Reddy Music'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await testDb.close();
    },
  );
}
