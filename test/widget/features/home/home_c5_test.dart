import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/config/remote_config.dart';
import 'package:ipr_mobile/core/config/remote_config_controller.dart';
import 'package:ipr_mobile/core/config/remote_config_repository.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/home/domain/entities/home_brand.dart';
import 'package:ipr_mobile/features/home/domain/entities/section_data.dart';
import 'package:ipr_mobile/features/home/presentation/widgets/home_blocks.dart';
import 'package:ipr_mobile/shared/widgets/brand_mark.dart';
import 'package:material_ui/material_ui.dart';

import '../../../unit/features/home/home_test_support.dart';
import 'home_harness.dart';

const _tall = Size(360, 4000);

/// Host permitido en las pruebas (`mediaHosts: staging.invalid`).
const _allowed = 'https://staging.invalid/brands/elitech.png';

FakeHomeRepository _repo(List<HomeBrand> brands) => FakeHomeRepository(
  categoryResults: [const Ok(SectionData([]))],
  brandResults: [Ok(SectionData(brands))],
  featuredResults: [const Ok(SectionData([]))],
);

RemoteConfigState get _withBtu => const RemoteConfigState(
  config: RemoteConfig(btuCalculatorEnabled: true),
  source: RemoteConfigSource.network,
);

void main() {
  group('Ciclo 5 · logos de marcas en Inicio (web: HomeBrands)', () {
    testWidgets('con logo de host permitido se pinta con BrandMark', (
      tester,
    ) async {
      await pumpHome(
        tester,
        repository: _repo(const [
          HomeBrand(slug: 'elitech', name: 'Elitech', logoUrl: _allowed),
        ]),
        size: _tall,
      );
      expect(find.byType(BrandMark), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsOneWidget);
    });

    testWidgets('sin logo o con host no permitido cae al nombre en texto', (
      tester,
    ) async {
      await pumpHome(
        tester,
        repository: _repo(const [
          HomeBrand(slug: 'copeland', name: 'Copeland'),
          HomeBrand(
            slug: 'gree',
            name: 'Gree',
            logoUrl: 'https://evil.invalid/gree.png',
          ),
        ]),
        size: _tall,
      );
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.text('Copeland'), findsOneWidget);
      expect(find.text('Gree'), findsOneWidget);
    });

    testWidgets('el botón con logo se anuncia con el nombre y abre la marca', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpHome(
        tester,
        repository: _repo(const [
          HomeBrand(slug: 'elitech', name: 'Elitech', logoUrl: _allowed),
        ]),
        size: _tall,
      );
      final label = find.bySemanticsLabel('Marca Elitech');
      expect(label, findsOneWidget);
      expect(
        tester.getSize(find.byType(OutlinedButton).last).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(destinationOf(tester), '/catalog/brands/elitech');
      handle.dispose();
    });

    testWidgets('el tope sube a 18 marcas', (tester) async {
      final brands = [
        for (var i = 0; i < 25; i++) HomeBrand(slug: 'm$i', name: 'Marca $i'),
      ];
      await pumpHome(tester, repository: _repo(brands), size: _tall);
      expect(find.text('Marca 17'), findsOneWidget);
      expect(find.text('Marca 18'), findsNothing);
      expect(BrandChips.defaultMaxShown, 18);
    });

    testWidgets('texto al 200 % con logos y nombres, sin desbordes', (
      tester,
    ) async {
      await pumpHome(
        tester,
        repository: _repo([
          const HomeBrand(slug: 'elitech', name: 'Elitech', logoUrl: _allowed),
          for (var i = 0; i < 17; i++)
            HomeBrand(slug: 'm$i', name: 'Marca muy larga número $i'),
        ]),
        size: const Size(320, 4000),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Ciclo 5 · Inicio: accesos y orden de bloques', () {
    testWidgets('«Equipo de Ingeniería» abre /support/engineering', (
      tester,
    ) async {
      await pumpHome(tester, repository: _repo(const []), size: _tall);
      await tester.tap(find.text('Equipo de Ingeniería'));
      await tester.pumpAndSettle();
      expect(destinationOf(tester), '/support/engineering');
    });

    testWidgets('el acceso es un botón con objetivo de 48 dp o más', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpHome(tester, repository: _repo(const []), size: _tall);
      final tile = find.bySemanticsLabel('Equipo de Ingeniería');
      expect(tile, findsOneWidget);
      expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
      handle.dispose();
    });

    testWidgets('Marcas va antes de la calculadora de BTU, como en la web', (
      tester,
    ) async {
      await pumpHome(
        tester,
        repository: _repo(const [HomeBrand(slug: 'elitech', name: 'Elitech')]),
        size: _tall,
        extra: [remoteConfigProvider.overrideWithBuild((_, _) => _withBtu)],
      );
      final brandsTitle = find.descendant(
        of: find.byType(ListView),
        matching: find.text('Marcas'),
      );
      expect(brandsTitle, findsOneWidget);
      final brandsY = tester.getTopLeft(brandsTitle).dy;
      final btuY = tester.getTopLeft(find.text('Calculadora de BTU')).dy;
      expect(brandsY, lessThan(btuY));
    });
  });
}
