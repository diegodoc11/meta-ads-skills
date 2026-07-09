---
name: meta-ads
description: Operación del Meta Ads CLI (`meta`) ya instalado. Úsalo cuando el usuario quiera listar/crear/actualizar campañas, ad sets, ads, creatives, querys de insights con filtros y breakdowns, o manejar catálogos y datasets de Meta. Incluye recipes (reporte diario de spend/CTR/conversions, crear campaña en PAUSED para A/B, audit de cuenta, automatización con jq), patrones de output (table/json/plain) y **segmentación avanzada (intereses, edad, género, públicos) vía el SDK `facebook-business` incluido** — porque el CLI solo segmenta por país. Si el CLI aún no está instalado, redirige al skill `meta-ads-setup`. Triggers: "meta ads campaign list/create", "insights de mi cuenta meta", "crear campaña meta", "reporte de ads", "spend de la última semana", "ROAS de campaña X", "crear ad creative", "listar adsets meta", "segmentar por intereses", "poner intereses/edad/género en el adset", "cómo segmentar en meta ads", "targeting detallado".
---

# Meta Ads CLI — Uso operativo

CLI: `meta` (instalado vía `uv tool install meta-ads`). Auth pre-cargada desde `~/.env-meta-ads` (variables `ACCESS_TOKEN` y `AD_ACCOUNT_ID`).

**Si el comando `meta` no existe o `meta auth status` falla, deriva al skill `meta-ads-setup` antes de continuar.**

---

## Cheatsheet de comandos

```bash
# Auth
meta auth status

# Listing
meta ads adaccount list
meta ads page list
meta ads campaign list
meta ads adset list
meta ads ad list
meta ads creative list

# Insights (reads)
meta ads insights get --date-preset last_7d --fields spend,impressions,clicks,ctr,cpc
meta ads insights get --campaign_id <ID> --date-preset last_30d --fields spend,conversions,roas
meta ads insights get --breakdowns age,gender --date-preset last_7d

# Crear (todo se crea PAUSED por default)
meta ads campaign create --name "..." --objective OUTCOME_SALES --daily-budget 5000
meta ads adset create <CAMPAIGN_ID> --name "..." --optimization-goal LINK_CLICKS --billing-event IMPRESSIONS --bid-amount 500 --targeting-countries US
meta ads creative create --name "..." --page-id <PAGE_ID> --image ./img.jpg --body "..." --title "..." --link-url "..." --call-to-action SHOP_NOW
meta ads ad create <ADSET_ID> --name "..." --creative-id <CREATIVE_ID>

# Activar
meta ads campaign update <ID> --status ACTIVE
meta ads adset update <ID> --status ACTIVE
meta ads ad update <ID> --status ACTIVE

# Catálogos
meta ads catalog create --name "..."
meta ads product-item create --catalog-id <ID> --retailer-id <SKU> --name "..." --url "..." --price "999" --currency USD --image-url "..."
meta ads product-set list --catalog-id <ID>

# Datasets (pixels)
meta ads dataset create --name "..."
meta ads dataset connect <DATASET_ID> --ad-account-id <AD_ACC_ID> --catalog-id <CATALOG_ID>
```

**Notas**:
- Budgets en **centavos de la moneda** del ad account (`5000` = `$50.00`)
- Bid amounts también en centavos
- IDs de ad account siempre con prefijo `act_`
- Output formats globales: `-o table` (default, humano), `-o json` (para `jq`), `-o plain` (para `awk/cut/sort`)
- Modo no interactivo: `--no-input --force` (para CI/scripts)
- **Segmentación: el CLI solo hace país** (`--targeting-countries`). Intereses, edad, género, comportamientos, públicos y placements se hacen con el SDK incluido → ver sección **Segmentación avanzada** más abajo. (No existe `meta ads targeting search`.)

---

## Recipes comunes

### 1. Reporte de los últimos 7 días (resumen de cuenta)

```bash
meta ads insights get --date-preset last_7d \
  --fields spend,impressions,clicks,ctr,cpc,actions
```

Para parsear con jq:
```bash
meta ads insights get -o json --date-preset last_7d \
  --fields spend,impressions,ctr | jq '.[0]'
```

### 2. Reporte por campaña (spend + ROAS, top performers)

```bash
meta ads campaign list -o json --fields id,name,status | \
  jq -r '.[] | select(.status=="ACTIVE") | .id' | \
  while read id; do
    echo "=== $id ==="
    meta ads insights get --campaign_id "$id" --date-preset last_30d \
      --fields name,spend,purchase_roas,conversions
  done
```

### 3. Crear campaña + adset + creative + ad (queda en PAUSED)

```bash
# 1) Campaign
CAMPAIGN_ID=$(meta ads campaign create -o plain \
  --name "Test - PAUSED" --objective OUTCOME_TRAFFIC --daily-budget 1000 \
  | awk '{print $1}')

# 2) AdSet
ADSET_ID=$(meta ads adset create "$CAMPAIGN_ID" -o plain \
  --name "Test AdSet" --optimization-goal LINK_CLICKS \
  --billing-event IMPRESSIONS --bid-amount 200 \
  --targeting-countries US | awk '{print $1}')

# 3) Creative (necesita PAGE_ID — obtener con `meta ads page list`)
CREATIVE_ID=$(meta ads creative create -o plain \
  --name "Test Creative" --page-id <PAGE_ID> \
  --image ./hero.jpg --body "Headline" --title "CTA" \
  --link-url "https://example.com" --call-to-action SHOP_NOW \
  | awk '{print $1}')

# 4) Ad (queda PAUSED — listo para revisar antes de activar)
meta ads ad create "$ADSET_ID" --name "Test Ad" --creative-id "$CREATIVE_ID"
```

### 4. Audit rápido: campañas activas con bajo CTR

```bash
meta ads insights get -o json --date-preset last_14d \
  --fields campaign_name,spend,ctr,impressions \
  --level campaign | \
  jq '[.[] | select((.ctr | tonumber) < 1.0 and (.spend | tonumber) > 50)]'
```

### 5. Pausar una campaña

```bash
meta ads campaign update <CAMPAIGN_ID> --status PAUSED
```

### 6. Breakdown demográfico

```bash
meta ads insights get --date-preset last_30d \
  --breakdowns age,gender \
  --fields spend,impressions,ctr,conversions
```

Otros breakdowns útiles: `country`, `region`, `publisher_platform`, `platform_position`, `device_platform`, `placement`.

---

## Segmentación avanzada: intereses, edad, género (el CLI NO puede — usa el SDK)

⚠️ **Límite real del CLI:** `meta ads adset create` solo acepta `--targeting-countries` (país). **NO** pone intereses, edad, género, comportamientos, públicos personalizados/similares ni placements. Y `meta ads adset update` **no** puede tocar la segmentación. **No existe** ningún comando `meta ads targeting search`.

**La solución:** el paquete `meta-ads` trae el **SDK oficial `facebook-business`** de Python. Con un script corto haces TODA la segmentación del Administrador de Anuncios. El intérprete correcto (el del propio CLI, ya trae el SDK) es:

```bash
# Ruta por defecto (Linux / WSL / Mac):
PY=~/.local/share/uv/tools/meta-ads/bin/python
# Alternativa portable si `uv` está en el PATH:
PY="$(uv tool dir)/meta-ads/bin/python"
# Cargar credenciales antes de correr cualquier script:
set -a && source ~/.env-meta-ads && set +a
```

### Flujo recomendado
1. Crea campaña y conjunto con el **CLI** (con `--targeting-countries` para el país base).
2. **Enriquece la segmentación** del conjunto con el **SDK** (intereses, edad, género).

### Paso 1 — Buscar los IDs de interés

```python
# buscar_intereses.py   →   $PY buscar_intereses.py
import os
from facebook_business.api import FacebookAdsApi
from facebook_business.adobjects.adaccount import AdAccount

FacebookAdsApi.init(access_token=os.environ["ACCESS_TOKEN"])
acct = AdAccount(os.environ["AD_ACCOUNT_ID"])

RUIDO = ("acceso a facebook", "dispositivo", "propietario de", "galaxy", "vivo",
         "oppo", "cumplen años", "recién casados", "celular")  # basura frecuente

for q in ["Emprendimiento", "Inteligencia artificial", "Marketing digital", "E-commerce"]:
    print(f"\n### '{q}'")
    for r in acct.get_targeting_search(params={"q": q, "type": "adinterest", "limit": 8}):
        d = r._data if hasattr(r, "_data") else dict(r)
        nombre = d.get("name", ""); tam = d.get("audience_size_lower_bound") or 0
        if any(n in nombre.lower() for n in RUIDO):   # filtra el ruido
            continue
        print(f"  • {nombre}  (ID {d.get('id')})  ~{tam:,}")
```

⚠️ Los **nombres de personas/gurús** (ej. "Alex Hormozi") casi nunca son intereses segmentables — devuelven basura. Segmenta por **temas** (emprendimiento, IA, marketing, e-commerce), no por personas.

### Paso 2 — Aplicar la segmentación a un conjunto existente

```python
# segmentar.py   →   pon tu ADSET_ID y los IDs que elegiste, luego  $PY segmentar.py
import os
from facebook_business.api import FacebookAdsApi
from facebook_business.adobjects.adset import AdSet

FacebookAdsApi.init(access_token=os.environ["ACCESS_TOKEN"])
ADSET_ID = "1234567890"          # <-- id de tu conjunto (meta ads adset list)

targeting = {
    "geo_locations": {"countries": ["CO", "MX", "PE", "EC", "CL", "AR"]},
    "age_min": 25,
    "age_max": 55,
    "genders": [],               # [] = todos ; [1] = hombres ; [2] = mujeres
    "flexible_spec": [
        # Grupo A  Y  Grupo B  (intersección). Dentro de cada grupo, los intereses van con O.
        {"interests": [
            {"id": 6003371567474, "name": "Espíritu empresarial"},
            {"id": 6003221485467, "name": "Comercio electrónico"},
        ]},
        {"interests": [
            {"id": 6002898176962, "name": "Inteligencia artificial"},
            {"id": 6003127206524, "name": "Marketing digital"},
        ]},
    ],
    "targeting_automation": {"advantage_audience": 0},  # 0 = mandan tus intereses ; 1 = Advantage+ amplía
}

AdSet(ADSET_ID).api_update(params={"targeting": targeting})
print("✅ Segmentación aplicada")
```

**Cómo funciona `flexible_spec`:** cada bloque `{"interests": [...]}` significa "cumple **al menos uno**" (O interno). Varios bloques se combinan con **Y** (intersección). El ejemplo = *(negocios O e-commerce)* **Y** *(IA O marketing)* → gente de negocios que además le interesa la IA. Un solo bloque con todos los intereses = audiencia amplia (O de todo).

**Verificar lo aplicado** (alcance estimado incluido):

```python
a = AdSet(ADSET_ID); a.api_get(fields=["name", "targeting"])
print(a["targeting"])
est = a.get_delivery_estimate(fields=["estimate_mau_lower_bound", "estimate_mau_upper_bound"])
print("Alcance:", est[0]._data if est else "s/d")
```

### Gotchas de segmentación (aprendidos en producción)

| Síntoma | Causa | Fix |
|---|---|---|
| `Se requiere la marca de público Advantage` | Falta `targeting_automation.advantage_audience` | Añádelo con `0` o `1` |
| `age_max no puede ser menor a 65` | Con `advantage_audience: 1` no se permite edad máx < 65 | Usa `advantage_audience: 0` para fijar 25–55, o no pongas `age_max` |
| El conjunto exige `bid_amount` al crearse | La cuenta tiene estrategia de puja con **tope** por defecto | Pasa `--bid-amount` (CLI) o `bid_amount` (SDK), **en centavos**. Un tope alto casi no restringe (el gasto lo topa el presupuesto diario) |
| Los intereses no "pegan" / se amplía solo | `advantage_audience: 1` amplía más allá de tus intereses | Pon `advantage_audience: 0` |
| La búsqueda de interés devuelve dispositivos/basura | Ruido normal del endpoint | Filtra por lista de palabras (ver script) |
| `must be a valid Instagram account id` con `instagram_actor_id` | Campo viejo, ya no sirve | Usa **`instagram_user_id`** en el `object_story_spec` del creativo |

**Regla de oro:** todo lo que el Administrador de Anuncios deja tocar en segmentación se puede hacer con `AdSet(id).api_update(params={"targeting": {...}})`. El CLI es para el flujo rápido (país + presupuesto + puja); el SDK es para la segmentación fina.

---

## Objetivos (`--objective`) más usados

| Objective | Cuándo usarlo |
|---|---|
| `OUTCOME_TRAFFIC` | Llevar gente al sitio (clicks) |
| `OUTCOME_AWARENESS` | Reach / brand recall |
| `OUTCOME_ENGAGEMENT` | Interacciones, comments, follows |
| `OUTCOME_LEADS` | Form leads (Lead Ads) |
| `OUTCOME_SALES` | Conversiones de compra (requiere Pixel) |
| `OUTCOME_APP_PROMOTION` | Instalaciones / engagement de app |

## Optimization goals comunes (`--optimization-goal`)

`LINK_CLICKS`, `LANDING_PAGE_VIEWS`, `IMPRESSIONS`, `REACH`, `OFFSITE_CONVERSIONS`, `LEAD_GENERATION`, `THRUPLAY` (video), `POST_ENGAGEMENT`.

## Calls to action válidos (`--call-to-action`)

`SHOP_NOW`, `LEARN_MORE`, `SIGN_UP`, `DOWNLOAD`, `BOOK_TRAVEL`, `CONTACT_US`, `GET_QUOTE`, `SUBSCRIBE`, `APPLY_NOW`, `WATCH_MORE`.

---

## Output formats

```bash
# Tabla legible (default)
meta ads campaign list

# JSON para jq / scripts
meta ads campaign list -o json

# Tab-separated para awk/cut/sort
meta ads campaign list -o plain
```

Flag global. Va antes del subcomando: `meta -o json ads campaign list`.

---

## Tips de automatización

- **Cron de reportes**: combinar `meta ads insights get -o json` con un script Python/Bun que pivotee y mande a Slack/Notion/Discord
- **Suspender campañas que pasen un threshold**: `meta ads campaign list -o json | jq` filter por CPA/spend → loop con `meta ads campaign update --status PAUSED`
- **Idempotencia**: chequear si un nombre de campaña ya existe antes de crear (`campaign list` + grep) para evitar duplicados en runs repetidos
- **Logs**: agregar `--debug` para troubleshooting (imprime el HTTP request al endpoint de Meta)
- **CI/CD**: usar `--no-input --force` para suprimir prompts interactivos. Exit codes: 0 = ok, 3 = auth, 4 = API error, 1 = generic

---

## Gotchas frecuentes

| Síntoma | Causa | Fix |
|---|---|---|
| `(#200) Permissions error` al crear ads | Falta `pages_manage_ads` o el system user no tiene control sobre la Page | Verificar permisos en Business Suite → Páginas → asignación |
| `Bid amount must be at least X` | Bid muy bajo para el optimization goal/país | Subir `--bid-amount` (recordar: en centavos) |
| Campaña creada sin error pero no aparece en Ads Manager | Filtro de UI por status — está en PAUSED | Cambiar filtro a "All" o activar con `--status ACTIVE` |
| `Invalid parameter` en insights | Field name mal escrito o no aplicable al level | Ver lista de fields válidos por level (account/campaign/adset/ad) |
| `--targeting-countries US` no funciona | Versión vieja del CLI o flag mal escrito | `meta --version` debe ser >= 1.0.1 |
| Insights vacíos en cuenta nueva | No hay tráfico todavía / fechas fuera de rango | Sanity-check con `--date-preset maximum` |

---

## Referencia: documentación oficial

- CLI: la referencia autorizada es `meta --help` y `meta ads <recurso> --help` en local
- Marketing API / SDK: [Marketing API reference](https://developers.facebook.com/docs/marketing-api) — el SDK `facebook-business` viene con el CLI (ver sección **Segmentación avanzada**)
- Intereses / targeting: **no** existe `meta ads targeting search`; usa `AdAccount(id).get_targeting_search(...)` del SDK (ver sección **Segmentación avanzada**)

Si el usuario pregunta por un comando exacto que no esté aquí, sugerir `meta ads <recurso> --help` para ver flags disponibles.
