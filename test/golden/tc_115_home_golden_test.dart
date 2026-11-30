// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/home/data/mappers/home_mappers.dart';
import 'package:ipr_mobile/features/home/domain/entities/home_brand.dart';
import 'package:ipr_mobile/features/home/domain/entities/home_category.dart';
import 'package:ipr_mobile/features/home/domain/entities/section_data.dart';
import 'package:ipr_mobile/features/home/home.dart';
import 'package:ipr_mobile/features/home/home_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../mocks/test_providers.dart';
import '../unit/features/home/home_test_support.dart';
import 'support/paridad_goldens_support.dart';

/// Las 8 categorías raíz del inventario (datos sintéticos).
const _names = [
  'Aire Acondicionado',
  'Refrigeración',
  'Eléctricos',
  'Materiales y Consumibles',
  'Herramientas',
  'Tableros y Controles',
  'Ventilación',
  'Refrigerantes',
];

Widget _homeScene({required double textScale, required Size size}) {
  final repository = FakeHomeRepository(
    categoryResults: [
      Ok(
        SectionData([
          for (var i = 0; i < _names.length; i++)
            HomeCategory(id: i + 1, slug: 'cat-${i + 1}', name: _names[i]),
        ]),
      ),
    ],
    brandResults: [
      const Ok(
        SectionData([
          HomeBrand(slug: 'elitech', name: 'Elitech'),
          HomeBrand(slug: 'copeland', name: 'Copeland'),
        ]),
      ),
    ],
    featuredResults: [
      Ok(
        SectionData(
          mapProducts([
            fixture('ProductSummary.priced.json'),
            fixture('ProductSummary.on-request.json'),
            fixture('ProductSummary.out-of-stock.json'),
          ]),
        ),
      ),
    ],
  );
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: HomeScreen()),
      ),
    ],
  );
  return goldenScreen(
    size: size,
    textScale: textScale,
    overrides: testOverrides(
      extra: [homeRepositoryProvider.overrideWithValue(repository)],
    ),
    router: router,
  );
}

void main() {
  runCiGoldens(() {
    goldenTest(
      'TC-115 · AC-001-1 · AC-002-1/2 · AC-004-1 · AC-005-1 · inicio a 360 dp',
      fileName: 'tc_115_home_x1.0',
      // El inicio tiene temporizadores propios (carrusel): no se espera a que
      // "se asiente", se avanzan los cuadros que dan los datos simulados.
      pumpBeforeTest: pumpNTimes(4, const Duration(milliseconds: 100)),
      builder: () => GoldenTestGroup(
        columns: 1,
        children: [
          GoldenTestScenario(
            name: 'buscador, WhatsApp, 8 categorías, más vendidos y marcas',
            child: _homeScene(
              textScale: 1,
              size: const Size(goldenWidth, 3000),
            ),
          ),
        ],
      ),
    );
  });
}
