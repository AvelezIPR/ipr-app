import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/features/catalog/domain/entities/category_node.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

/// Chips con las subcategorías directas de la categoría que se está viendo
/// (web: `categoria-producto`, «Subcategorías»), en el orden del servidor.
///
/// Van en una sola fila con desplazamiento horizontal: los chips no se
/// parten ni se recortan al texto grande y cada uno mide al menos 48 dp. Una
/// subcategoría sin nombre o sin slug se descarta; sin ninguna válida no se
/// pinta nada.
class SubcategoryChips extends StatelessWidget {
  const new({required this.subcategories, super.key});

  final List<CategoryNode> subcategories;

  @override
  Widget build(BuildContext context) {
    final valid = [
      for (final node in subcategories)
        if (node.slug.trim().isNotEmpty && node.name.trim().isNotEmpty) node,
    ];
    if (valid.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: l10n.catalogSubcategoriesLabel,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: IprSpace.s4,
          vertical: IprSpace.s1,
        ),
        child: Row(
          children: [
            for (var i = 0; i < valid.length; i++) ...[
              if (i > 0) const SizedBox(width: IprSpace.s2),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                onPressed: () =>
                    unawaited(context.push(Routes.categoryList(valid[i].slug))),
                child: Text(valid[i].name.trim()),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
