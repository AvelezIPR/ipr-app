# Guía de entrega del BFF `/mobile/v1` para la paridad (Olas 1–3)

| | |
|---|---|
| **Fecha** | 2026-11-30 |
| **Para quién** | Quien integre, complete o revise el BFF en `ipr-frontend` (responsable técnico del sitio, ADR-001 C1). |
| **Fuentes** | [plan_paridad_web.md](plan_paridad_web.md) (§5, §6, §7.1), `docs/05_api/openapi.yaml` (fuente de verdad), `contract/openapi.yaml` + `.sha256` (copia fijada), `tool/mock_bff/` (mock con `--demo`), `test/unit/tool/contract_and_mock_test.dart`, y el código de `C:\Users\empr16\ipr-frontend` (solo lectura). |

**Convención** (igual que el plan): **HECHO** = comprobado en código o ejecutado · **PROPUESTA** · **por confirmar** = no verificable desde estos repositorios. Esfuerzo S/M/L, sin fechas.

---

## 1. Resumen

1. **HECHO — corrige el plan:** el BFF **sí existe** en `ipr-frontend`, rama `feat/mobile-v1-bff-wave1`, commit `6cac9d7` (2026-11-27, 60 archivos, 24 endpoints, snippets `wp-snippets/ipr-mobile-auth.php` y `ipr-cart-handoff.php` ampliados). El plan (§1.3, §7.1) lo da por inexistente porque se miró otra rama.
2. **HECHO:** esa rama **no está en `main`** (`git merge-base --is-ancestor 6cac9d7 main` falla) y `deploy.yml` solo despliega desde `main`: la app aún no puede hablar con un servidor real.
3. **HECHO:** todos los campos de paridad (§2) están implementados; `npm run test:mobile` pasa (54/54) y las muestras reales del BFF validan contra `contract/openapi.yaml` con el validador de la app (§4).
4. **Pendiente de verdad:** integrar y desplegar a staging, instalar los snippets de WordPress, activar los interruptores de entorno, y cerrar 3 discrepancias (categorías vacías, `purchasable` del padre variable, variación con eje «cualquiera»; §3 y §5).
5. **Fuera de este BFF:** Ola 4 (editorial), enlaces profundos (D-W07), fuente oficial de cifras (D-W06) y calculadora (D-08).

---

## 2. Campos y endpoints nuevos o ampliados

Todos son **aditivos y opcionales** salvo donde se indique: un BFF básico que no los envíe sigue funcionando (la app cae al comportamiento de producto simple). «Regla de la app» = lo que la app hace al leer; descarta lo inválido y nunca lanza.

### 2.1 Catálogo y carrito (Ola 1)

| Campo | Tipo / oblig. | Fuente probable en la web (verificada) | Regla de la app al leerlo | Estado en la rama |
|---|---|---|---|---|
| `ProductSummary.hasVariants` | boolean · opcional (ausente = false) | `normalizeWcProduct`, `src/lib/woocommerce.ts:270` (`raw.type === "variable"`) → `src/lib/mobile/dto.ts:325` | Solo `== true` cuenta. Tarjeta: «Desde $X» + «Ver opciones»; no se compra desde la tarjeta. | HECHO |
| `ProductSummary.priceFrom` | número COP ≥ 0 o null · opcional, solo con `hasVariants` | El `price` del padre variable en WooCommerce es el menor de sus variaciones (`woocommerce.ts:271`) → `dto.ts:349` | Se ignora sin `hasVariants`; `0` o ilegible = ausente (tarjeta «Desde» sin cifra). | HECHO; **por confirmar** que WooCommerce excluya variaciones no publicadas del mínimo |
| `ProductSummary.variantLabel` | string o null · opcional; solo en líneas de `/cart/validate` cuyo `id` es una variación | Atributos de la variación unidos con « · », `woocommerce.ts:1136` | No vacío → la línea se llama «Nombre · etiqueta». | HECHO |
| `minQuantity` / `maxQuantity` (en `ProductSummary`, líneas de `/cart/validate` y `ProductVariant`) | entero 1–99 o null · opcional | `ipr_disponibilidad.min_compra/max_compra`: `parseAvailability`, `src/lib/availability.ts:55` → `dto.ts:284`. El snippet #70 de WordPress que lo calcula **no está en `wp-snippets/`**: por confirmar | `QuantityRange.fromContract`: lo que no sea entero 1–99 se ignora; `max < min` descarta **ambos** (vuelve a 1–99). Se recorta al añadir, cambiar y revalidar. | HECHO; snippet #70 **por confirmar** en staging |
| `ProductDetail.variantAxes[]` `{slug, name, options[{value, label}]}` | array · opcional (vacío o ausente = simple) | Atributos con `variation: true`, `buildProductVariants`, `woocommerce.ts:310` → `dto.ts:405`. `slug` = `pa_` + nombre en minúsculas (opaco; no es el slug real de WooCommerce, solo debe coincidir con `selection.axis`) | Eje sin `slug`/`name` o sin opciones válidas se descarta; opción sin `value` se descarta; `label` vacío → usa `value`. | HECHO |
| `ProductDetail.variants[]` ≤ 100 `{id, sku, price, availability, purchasable, minQuantity, maxQuantity, image, selection[{axis, value}]}` | array · opcional | `loadVariations`, `woocommerce.ts:1392` (`wc/v3/products/{id}/variations?per_page=100`, solo `status = publish`) → `dto.ts:425` | `id` entero ≥ 1 o se descarta; pares de `selection` vacíos se ignoran; **eje ausente = «cualquiera»**; precio ausente/0 → «Más información»; disponibilidad desconocida → no comprable. Es variable **solo si** hay ejes **y** variaciones (`product_detail.dart:97`). | HECHO |
| **Variación en el carrito** | No hay campo `variationId`: la variación viaja como `CartItem.id` (`{id, quantity}`, `additionalProperties: false`) en `/cart/validate` y `/checkout` | BFF: `fetchMobileCartLines`, `woocommerce.ts:1077`. WordPress: `wp-snippets/ipr-cart-handoff.php:452-462` (`wc_get_product` → si es `WC_Product_Variation`, `add_to_cart(padre, cantidad, variación)`); ticket por `POST /wp-json/ipr/v1/handoff-ticket` | `id` de padre variable → línea `not_found` (`dto.ts:765`): la app nunca compra un padre. | HECHO; con «cualquiera» **por confirmar** (§3, paso 2) |

### 2.2 Portada, contacto, marcas y categorías (Olas 2–3)

| Campo | Tipo / oblig. | Fuente probable en la web (verificada) | Regla de la app al leerlo | Estado en la rama |
|---|---|---|---|---|
| `/config` → `home.banners[]` ≤ 10 `{id, alt, image, target}` | opcional; si existe, los 4 campos son obligatorios | `MAIN_SLIDES`, `src/features/home/slides.ts` → `config-data.ts:324` (usa `mobile ?? desktop`; la app espera 4:3 vertical) | `id` ≤ 80, `alt` ≤ 400, imagen **https** con host y sin credenciales (el host de medios lo limita el widget, SC-043). `target` inválido o `kind` desconocido → **se descarta el banner entero**. Sin avance automático. | HECHO (5 campañas) |
| `home.stats[]` ≤ 6 `{id, value, unit?, label, target?}` | opcional | **Hoy constantes en código** (`config-data.ts:344`: «+30», «+10.000», sedes = `SEDES` sin `upcoming`) → D-W06 | `id`, `value` (≤ 80), `label` obligatorios; `target` inválido se ignora y **la cifra se conserva**. Con cifras del servidor la app no muestra las calculadas. | HECHO; fuente oficial **PENDIENTE** (D-W06) |
| `home.highlights[]` ≤ 6 `{id, eyebrow?, title, body, cta, image?, target}` | opcional | Textos fijos en `config-data.ts:380` (ingeniería, capacitaciones, RSE, actividades) | `id`, `title`, `body`, `cta` (≤ 80) y `target` obligatorios; sin ellos se descarta; imagen opcional https. | HECHO |
| `HomeTarget.kind` | enum de 10 | `slideHrefToHomeTarget`, `config-data.ts:196` (traduce rutas web; fuera del dominio IPR → descarta) | Ver tabla 2.3. | HECHO |
| `contact.engineering.specialties[]` ≤ 6 `{id, name, description?, whatsappMessage?, contacts[≤20]{id, city, email?, whatsapp?, phoneDisplay?, phoneDial?}}` | opcional; cada contacto con ≥ 1 canal | `SPECIALTIES`, `AIRE_CONTACTS`, `REFRIGERACION_CONTACTS` en `src/lib/engineering-team-data.ts` → `config-data.ts:296`. Filtro de buzones corporativos `CORPORATE_ENGINEERING_EMAIL_RE` (AC-080-2) | WhatsApp `^\d{8,15}$`; `phoneDial` `^\+?\d{6,15}$`; correo válido. Contacto sin **ningún** canal válido se descarta; especialidad sin contactos se descarta; `phoneDisplay` solo si hay `phoneDial`. | HECHO |
| `GET /brands/{slug}` → `BrandLanding {slug, blocks[≤12]}` | endpoint nuevo; **404 = marca sin contenido** (la app muestra solo productos) | `getMobileBrandLanding`, `src/lib/mobile/brand-adapter.ts:918`; datos en `src/lib/brand-landing-data.ts` y `src/content/brands/*` (12 dedicadas: Daikin, Samsung, Midea, Gree, Hisense, Trane, Rowa, Danfoss, Aspen, Full Gauge, Elitech, IPR) | Bloque de `type` desconocido se omite. `hero` exige `title`; `text` exige `body`; `highlights`/`faq` ≥ 1 ítem `{title, body}` (≤ 12); `cta` exige `title`, `ctaLabel` y `target` (botón sin ambos no se pinta). Texto plano. `accentColor` `#RRGGBB` **solo si contrasta ≥ 4,5:1 con blanco** (Midea #0098D1 se descarta). Coherencia con `Brand.hasLanding` en `GET /brands`: la rama lo calcula con la misma función. | HECHO |
| `GET /categories` → orden y `productCount` | `productCount` entero ≥ 0 · opcional | `toCategoryTree`, `dto.ts:523` (3 raíces fijas: `aire-acondicionado`, `refrigeracion`, `ventilacion`; hijos por `menu_order` y luego alfabético; `getCategories` en `src/lib/wc/meta.ts`). La web: `src/lib/menu-tree.ts`, `docs/estructura-de-categorias.md` | La app **no reordena** (AC-010-5). **No lee `productCount`** (solo `id`, `slug`, `name`, `parentId`, `children`; `catalog_mappers.dart:34`): es informativo. | HECHO, pero **contradice el contrato** (§3, paso 6) |
| `BrandRef.logoUrl` (en `brand` de `ProductSummary` y `ProductDetail`) | string https o null · **aditivo, opcional** (ausente = sin logo) | Misma fuente que `/brands` → `logoUrl` (`getBrandLogo`, `src/lib/brands.ts`); la web ya muestra el logo en la ficha (commit `f86a262`, `ProductBuyBox.tsx`) | `ImageRef.httpsUrlOrNull`: solo **https**, con host y sin credenciales; si no, se descarta. La ficha pinta el logo (alto 32 dp, `contain`) solo si el host está en `mediaHosts` (SC-043); sin logo, host no permitido o error de carga → el nombre de la marca como texto. **Responsable: BFF · esfuerzo S** (añadir el campo al adaptador de marca de producto y reutilizar el logo de `/brands`). **Demo (`--demo`):** `brand.logoUrl` sale del mismo mapa que `/brands` (hoy vacío: no hay URL de logos verificadas) y se añade un producto «con asesor» en Aire (`614-0099`, `out_of_stock`, con precio, `purchasable: false`) para ver «Hablar con un asesor». | App HECHO; BFF **PROPUESTA** |

### 2.3 `HomeTarget`: reglas por `kind` (también para destinos de `BrandBlock`)

| `kind` | `ref` | Validación en la app |
|---|---|---|
| `category`, `product`, `brand` | slug | `^[a-z0-9][a-z0-9._-]{0,199}$`; si no, se descarta el destino. |
| `sale`, `branches`, `engineering`, `support`, `calculator` | sin `ref` (se ignora) | `calculator` se oculta si `btuCalculatorEnabled` es false (D-08). |
| `web` | URL https | Con host, sin credenciales, ≤ 500; al abrir, solo el dominio de IPR (SC-036) y en navegador del sistema. |
| `whatsapp` | mensaje prellenado | 1–300 caracteres. |

---

## 3. Orden de implementación sugerido (por riesgo)

Se empieza por lo que mueve dinero y por lo que bloquea todo; lo de solo lectura y aditivo va al final.

| # | Paso | Riesgo | Esfuerzo | Criterio de salida |
|---|---|---|---|---|
| 0 | **PROPUESTA** — Revisar y fusionar `feat/mobile-v1-bff-wave1` (PR de 60 archivos), crear staging (C2), instalar en WordPress `ipr-mobile-auth.php` y el `ipr-cart-handoff.php` nuevo, y fijar secretos y entorno: `IPR_BFF_SECRET`, `HANDOFF_SECRET`, `WC_CONSUMER_KEY/SECRET`, `WC_SITE_URL`, `PQRS_EMAIL`, `MOBILE_MIN_*/MOBILE_REC_*` y los interruptores `MOBILE_FEATURE_CHECKOUT_ENABLED` y `MOBILE_FEATURE_PQRS_ENABLED` (**por defecto `false`**, fail-closed; con checkout en `false` responde 503 `feature_disabled`). `MOBILE_FEATURE_BTU_CALCULATOR_ENABLED` se queda en `false` (D-08). | Alto: bloquea todo | **L** | `GET /mobile/v1/config` responde 200 en staging con `ETag`. |
| 1 | **Snippet #70 (`ipr_disponibilidad`)** activo en staging: sin él `parseAvailability` devuelve «asesor» para todo y **nada es comprable** (`availability.ts:55`). | Alto | **S** | Un producto simple muestra `purchasable: true` y `maxQuantity` ≤ 99. |
| 2 | **Variación en carrito y pago** (`/cart/validate` → `/checkout` → ticket → carrito de WooCommerce), con el piloto VAR0416 (Alfa Coil Cleaner: 500 cc, 1 L, 1 galón). Probar también una variación con atributo «cualquiera»: `add_to_cart(padre, cantidad, variación)` sin el arreglo `variation` puede ser rechazado por WooCommerce (**por confirmar**; el contrato permite ejes ausentes y la app no puede enviar la opción elegida). **PROPUESTA:** hasta confirmarlo, marcar `purchasable: false` en variaciones con eje vacío. | Alto: dinero y pedidos | **M** | La línea del carrito de WooCommerce es la variación elegida, con su precio. |
| 3 | **`purchasable` del padre variable.** Hoy el BFF devuelve `purchasable: true` si el padre tiene precio y está disponible (`dto.ts:343`; la muestra `ProductSummaryVariable` lo confirma). El mock demo lo devuelve `false`. Si el padre llega con `hasVariants: true` pero **sin** `variantAxes`/`variants` (p. ej. todas sus variaciones sin publicar), la app lo trata como simple y podría añadir el padre; `/cart/validate` lo rechaza (`not_found`), así que no hay cobro erróneo, pero sí un error visible. **PROPUESTA (S, BFF):** `purchasable = !hasVariants && priced && in_stock`. **PROPUESTA (S, app):** tratar `hasVariants` sin variaciones como no comprable. | Medio | **S** | Un padre variable nunca es `purchasable`. |
| 4 | **Ficha variable y límites** (`variantAxes`, `variants`, `minQuantity`/`maxQuantity`): comparar contra el mock `--demo` (§4). | Medio | **S** | La ficha de la app deshabilita opciones inexistentes y respeta el máximo (galón: 3 en demo; el real viene de WordPress). |
| 5 | **`/config` → `home` y `engineering.specialties`**; luego **`GET /brands/{slug}`**. Solo lectura y aditivos. | Bajo | **S** | Inicio muestra carrusel, cifras y bloques; Ingeniería lista las ciudades. |
| 6 | **Categorías vacías — discrepancia contrato ↔ web ↔ BFF.** El contrato (`GET /categories`) y el plan (W1-02) dicen «sin `count = 0` salvo descendiente con productos». Desde el 26-nov-2026 la web **muestra todas, también las vacías** (`menu-tree.ts` cabecera; `docs/estructura-de-categorias.md`), y el BFF hace lo mismo (`dto.ts:518`; su prueba «conserva vacías»). La app las pinta tal cual (no lee `productCount`) y la categoría vacía ya tiene bloque comercial por WhatsApp. **HECHO:** la descripción de `openapi.yaml` ahora dice «incluye también las vacías, con `productCount`» y el pin SHA-256 se actualizó (§4.3). Si Marketing prefiere ocultarlas, decide el responsable del sitio (§5) y se revierte en contrato y BFF a la vez. | Bajo | **S** | Contrato, BFF y web dicen lo mismo. |

---

## 4. Cómo verificar que cumple

### 4.1 Pruebas del BFF (en `ipr-frontend`)

* **HECHO** (ejecutado 2026-11-30 sobre `6cac9d7`): `npm run test:mobile` → 54 pruebas, 15 suites, 0 fallos.
* **Brecha (HECHO):** el job del CI se llama «Mobile BFF Contract», pero esas pruebas **no leen `openapi.yaml`** (no existe `contract/` en `ipr-frontend`). Comprueban el comportamiento, no la conformidad con el contrato. **PROPUESTA (M):** copiar el contrato fijado al repositorio del sitio y validar en `test:mobile` las muestras de `tests/mobile/export-samples.ts`.

### 4.2 Muestras reales del BFF contra el contrato (validador de la app)

1. En `ipr-frontend`: `node --import ./tests/mobile/register-alias.mjs tests/mobile/export-samples.ts > samples.json` (emite por stdout muestras de `AppConfig`, `ProductSummary` simple/variable/sin precio, `ProductDetail` variable, `CartValidation`, `CheckoutSession`, `Category`, `Store`, 12 `BrandLanding`, pedidos y sesión).
2. Cada muestra se valida con `OpenApiContract.validate` de `tool/contract/openapi_contract.dart` frente al esquema nombrado.
3. **HECHO:** el 2026-11-30 se hizo con un script desechable (fuera del repositorio): **todas las muestras cumplen** (`AppConfig` con `home` y `specialties`, `ProductDetail` con ejes y variaciones, 3 raíces de `Category`, todas las `Store`, 12 `BrandLanding`). **PROPUESTA (S):** convertirlo en `tool/contract/validate_samples.dart` + paso de CI, porque hoy no existe.

### 4.3 Mock como oráculo, pruebas de contrato y pin SHA-256 (en `ipr-app`)

| Qué | Comando / archivo | Para qué |
|---|---|---|
| Mock con datos derivados de la web | `dart run tool/mock_bff/main.dart --demo` (`http://127.0.0.1:8787/mobile/v1`; `tool/mock_bff/mock_bff.dart`, `demo_data.dart`) | Forma esperada de variantes (`variants` con id 4701/4702/4703), `home`, `specialties`, `/brands/{slug}` (Daikin, Samsung, Midea). Comparar campo a campo con el BFF real. Los ids, slugs y textos de demostración **no son los reales**. |
| Escenarios de error | cabecera `X-Mock-Scenario: error:404\|429\|503\|502\|504\|426\|500` o `html403` | El BFF real debe responder con los mismos `code` de `Problem`. |
| Fixtures frente al contrato | `dart run ci/check_openapi_fixtures.dart` | QG-M06; también sintetiza un ejemplo válido de **cada** esquema. |
| Contrato ↔ mock ↔ cliente | `flutter test test/unit/tool/contract_and_mock_test.dart` | Validador, fixtures → código de la app, mock con el cliente real, toda ruta GET sin parámetros responde con su esquema y `--demo` cumple el contrato (`/config` con `home`, `/liquidaciones`, `/orders`). |
| Pin del contrato | `dart run ci/check_public_config.dart` (`ci/src/public_config_check.dart:119-132`) | Falla si `contract/openapi.yaml` no coincide con `contract/openapi.yaml.sha256`. |

**Cómo se actualiza el pin (PROPUESTA: no hay script; es manual).** Hoy ambas copias son idénticas, con LF (0 CR) y hash `a15b7e04d058713d57e9a6cfd058f1ecd5103234cc637ecf6e0997b1eea3aed5`.

1. Editar **solo** `docs/05_api/openapi.yaml` (fuente de verdad).
2. Copiarlo a `contract/openapi.yaml`.
3. Calcular la huella **del contenido con saltos de línea LF** (lo que git guarda y ve CI en Linux): `tr -d '' < contract/openapi.yaml | sha256sum`, y escribir el hash (64 hex; se tolera salto de línea final) en `contract/openapi.yaml.sha256`. No usar `sha256sum` directo sobre el archivo en Windows: con `core.autocrlf` el archivo local trae CRLF y la huella no coincidiría en CI (el verificador normaliza CRLF a LF antes de hashear).
4. Correr `check_public_config`, `check_openapi_fixtures` y `test/unit/tool`; actualizar fixtures y mock si el cambio añade campos.
5. Commit conjunto de los tres archivos. Nunca editar `contract/` por separado (el pin lo detecta).

### 4.3b Contra staging (cuando exista)

**PROPUESTA — humo mínimo**, con los ids reales por confirmar (los de demostración son ficticios):

| Llamada | Esperado |
|---|---|
| `GET /config` | 200, `ETag`; `home.banners` > 0; `contact.engineering.specialties` con ciudades. |
| `GET /products/{slug del padre VAR0416}` | `variantAxes` con 1 eje, `variants` con 3, ids de variación reales, `hasVariants: true`. |
| `POST /cart/validate` con el id de una variación | `status: available`, `variantLabel` presente; con el id del **padre** → `not_found`. |
| `POST /checkout` (Bearer, `Idempotency-Key`) y abrir `checkoutUrl` | 201; el carrito de WooCommerce trae la variación elegida. |
| `GET /brands/daikin` y `/brands/no-existe` | 200 con bloques / 404. |
| `GET /categories` | 3 raíces en orden; cada nodo con `productCount`. |

---

## 5. Lo que NO es de este BFF y decisiones pendientes

| Tema | Estado | Responsable |
|---|---|---|
| **Ola 4** (blog, RSE, capacitaciones, newsletter, `GET /content/*`, `/contact/directory` del plan §6.4–6.5) | **Fuera de alcance** (D-W03, opción A). El contrato no los define y el BFF no los implementa (verificado: no hay rutas `content` ni `contact` en `src/app/mobile/v1`). Lo editorial entra por `home.highlights` con destino `web`. | — |
| **D-W07 enlaces profundos web → app** | **PENDIENTE.** Del lado del sitio solo hay `public/.well-known/assetlinks.json` (huella en ceros) y `apple-app-site-association`, más `src/app/app/pedido/page.tsx` (retorno del pago). La política aprobada (CR-001, ST-124) admite solo `/app/pedido`. Falta D-14 (dominio y huellas de firma) y `DEF-008`. | Seguridad + responsable técnico del sitio |
| **D-W06 cifras institucionales** | **PENDIENTE.** Hoy son constantes en `config-data.ts`; el contrato ya las admite. Decidir dónde las mantiene Marketing (recomendación del plan: `/config`). | Marketing |
| **D-08 calculadora BTU** | Sigue apagada (`MOBILE_FEATURE_BTU_CALCULATOR_ENABLED=false`). | Ingeniería IPR |
| **D-W01 productos variables en el MVP** | Con un solo grupo convertido (VAR0416); el fallback «no comprable» del plan se logra con el paso 3 de §3. | Gerencia + Marketing |
| **Categorías vacías** (§3, paso 6) | Decisión de contrato. | Responsable técnico del sitio + Marketing |
| **Staging (C2) y snippets de WordPress** (§3, pasos 0–1) | Sin ellos no hay integración. `servers` del contrato apunta a `staging.example.invalid`. | Responsable técnico del sitio + TI |
| **Plan desactualizado** | `plan_paridad_web.md` §1 (punto 3), §7.1 y la fila «BFF real» dicen que el BFF no existe; este documento lo corrige. Su §5/W1-02 y el contrato describían «ocultar `count = 0`»: **corregido** (el contrato ahora dice que se incluyen las vacías, como la web y el BFF). | Quien mantiene el plan |
| **A. Aviso del envío** (`notices.shipping`; web `a5e0124`) — **HECHO:** la web indica que el envío tiene costo, no incluido, y que un asesor lo cotiza tras la compra («Total sin envío»). El texto del BFF (`src/lib/mobile/config-data.ts`, ~línea 485) habla de «retiro en sede según disponibilidad» y no menciona costo ni asesor. **Esfuerzo:** S (BFF) + S (app). | **En desarrollo en la app** (textos de carrito, pago y resultado). **PROPUESTA:** alinear el texto del BFF en la misma entrega. | Responsable técnico del sitio (BFF, ADR-001 C1) + equipo de la app |
| **B. Disponibilidad «asesor»** (`src/lib/availability.ts`) — **HECHO:** la web solo muestra «Disponible» o «Hablar con un asesor»; `toAvailabilityDto` (`src/lib/mobile/dto.ts`) mapea «asesor» a `out_of_stock`, que la app mostraba como «Agotado». **Esfuerzo:** S (app, sin cambio de contrato). **PROPUESTA** para el BFF: valor propio del enum `Availability` para «asesor» (cambio aditivo, **M**: contrato, pin SHA-256 y fixtures, §4.3). | **En desarrollo en la app** (etiquetas «Disponible» / «Hablar con un asesor»). El valor propio del enum queda **PROPUESTA** pendiente de decisión. | Equipo de la app (etiquetas); responsable técnico del BFF (enum) |
| **C. Rama del BFF atrasada** — **HECHO:** `feat/mobile-v1-bff-wave1` no incluye `d4d03f5` (atajo «Equipos Mini Split» como primer ítem de Aire, que repite el slug `mini-splits`: el BFF lo expondría como nodo duplicado en `GET /categories`) ni `a5e0124`. **Esfuerzo:** S (rebase; revisar el duplicado antes de integrar). | **Depende del responsable del BFF.** Debe rebasarse sobre `origin/main` de la web antes de integrar (§3, paso 0). | Responsable técnico del sitio (BFF, ADR-001 C1) |
| **D. Liquidaciones por marca** (web `c5da180`: «ofertas primero» y carruseles por marca agrupados en servidor) — **HECHO:** no está en la app. Requiere un campo aditivo y opcional en `GET /liquidaciones` (p. ej. `brandGroups`). La vitrina rotativa se descarta por el principio P5 (sin animaciones automáticas). Valor medio-bajo en móvil. **Esfuerzo:** M. | **Diferida** (valor medio-bajo; sin fecha). | Marketing (prioridad) + responsable técnico del BFF (campo) |
| **E. Logo de marca en la ficha** (web `f86a262`) — **HECHO:** no es solo de la app. La feature `product_detail` no puede importar el proveedor de marcas del catálogo (regla de capas de `ci/check_layer_rules.dart`) y el contrato de producto solo trae nombre y slug de marca. Requiere `brand.logoUrl` (aditivo) o mover el proveedor de marcas a `shared`. **Esfuerzo:** M. | **Diferida** (descartada por ahora). | Equipo de la app + responsable técnico del BFF |

## 6. Por confirmar

* Snippet #70 de WordPress (`ipr_disponibilidad`, plugin de cantidades): no está en `wp-snippets/`; su estado en staging/producción.
* `add_to_cart(padre, cantidad, variación)` con variación de eje «cualquiera».
* Que el `price` del padre variable (`priceFrom`) excluya variaciones no publicadas.
* Ids y slugs reales del piloto VAR0416 (los del demo son de demostración) y el mapa `GET /wp-json/ipr/v1/redirecciones-productos` (citado en `docs/productos-variables.md`, tampoco está en el repositorio).
* Que `MAIN_SLIDES[].mobile` siga siendo 4:3 para todas las campañas futuras (si falta, el BFF cae a la imagen de escritorio).
* Valores reales de entorno y secretos en staging/producción; despliegue (solo desde `main`).
* Tras el commit `a5e0124` de la web: que `notices.shipping` refleje el aviso de envío publicado (A), y que ningún otro consumidor del BFF trate `out_of_stock` como «Agotado» para «asesor» (B).
* Que la rama `feat/mobile-v1-bff-wave1` se rebase sobre `origin/main` de la web sin conflictos con `d4d03f5` y `a5e0124` (C).
