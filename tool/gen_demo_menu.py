#!/usr/bin/env python3
"""Regenera `_subcategories` de tool/mock_bff/demo_data.dart desde el menú de la web.

Lee https://iprpartesyrepuestos.com/api/menu (público; lo que muestra el menú
del sitio) o un JSON local, y reescribe la constante con la estructura
completa, el orden y los slugs REALES de WooCommerce (último tramo de la URL).

    python tool/gen_demo_menu.py              # descarga el menú vigente
    python tool/gen_demo_menu.py menu.json    # usa un volcado local

Después: dart format tool/mock_bff/demo_data.dart y correr las pruebas.

Un mismo slug solo puede estar una vez en el árbol. Si el menú lo repite (el
primer ítem de «Aire», «Equipos Mini Split», es un atajo a «Mini Splits», que
en WooCommerce cuelga de «Equipos de Aire Acondicionado»), se conserva la
ocurrencia más profunda, que es la jerarquía real.
"""

import json
import sys
import urllib.request

URL = 'https://iprpartesyrepuestos.com/api/menu'
TARGET = 'tool/mock_bff/demo_data.dart'
# clave del JSON de la web → slug de la categoría raíz de la app
DIVISIONS = {
    'aire': 'aire-acondicionado',
    'refri': 'refrigeracion',
    'vent': 'ventilacion',
}


def load(argv):
    if len(argv) > 1:
        with open(argv[1], encoding='utf-8') as f:
            return json.load(f)
    request = urllib.request.Request(URL, headers={'User-Agent': 'ipr-app-gen-demo-menu'})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def dart_string(text):
    return "'" + text.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"


def slug_of(node):
    return node['url'].rstrip('/').rsplit('/', 1)[-1]


def deepest(menu):
    """slug → mayor profundidad en la que aparece (atajos arriba, real abajo)."""
    found = {}

    def walk(node, depth):
        slug = slug_of(node)
        found[slug] = max(found.get(slug, 0), depth)
        for child in node.get('children') or []:
            walk(child, depth + 1)

    for key in DIVISIONS:
        for node in menu[key]:
            walk(node, 0)
    return found


def emit(node, seen, indent, depth, deepest_at):
    """Código Dart de un nodo (o '' si es un atajo repetido o ya se emitió)."""
    slug = slug_of(node)
    if slug in seen or depth < deepest_at[slug]:
        return ''
    seen.add(slug)
    title = node['title'].strip()
    kids = [
        emit(child, seen, indent + 1, depth + 1, deepest_at)
        for child in node.get('children') or []
    ]
    kids = [k for k in kids if k]
    pad = '  ' * indent
    if kids:
        inner = '\n'.join(kids)
        return f"{pad}_Node({dart_string(title)}, [\n{inner}\n{pad}], {dart_string(slug)}),"
    return f"{pad}_Node({dart_string(title)}, [], {dart_string(slug)}),"


def build(menu):
    seen = set()
    blocks = []
    deepest_at = deepest(menu)
    for key, root in DIVISIONS.items():
        nodes = [emit(n, seen, 2, 0, deepest_at) for n in menu[key]]
        nodes = [n for n in nodes if n]
        blocks.append(f"  '{root}': [\n" + '\n'.join(nodes) + '\n  ],')
    total = len(seen)
    code = (
        '/// Subcategorías de las tres divisiones: **todo el árbol del menú de la web**\n'
        '/// (nombres, orden y slugs reales de WooCommerce), generado con\n'
        '/// `tool/gen_demo_menu.py` desde `https://iprpartesyrepuestos.com/api/menu`.\n'
        '/// No se edita a mano: se vuelve a generar cuando el menú cambia.\n'
        f'/// ({total} categorías.)\n'
        'const _subcategories = <String, List<_Node>>{\n' + '\n'.join(blocks) + '\n};\n'
    )
    return code, total


def main(argv):
    code, total = build(load(argv))
    with open(TARGET, encoding='utf-8', newline='') as f:
        source = f.read()
    newline = '\r\n' if '\r\n' in source else '\n'
    start = source.index('/// Subcategorías de las tres divisiones')
    end = source.index('const _categories')
    source = source[:start] + code.replace('\n', newline) + newline + source[end:]
    with open(TARGET, 'w', encoding='utf-8', newline='') as f:
        f.write(source)
    print(f'{TARGET}: {total} categorías')


if __name__ == '__main__':
    main(sys.argv)
