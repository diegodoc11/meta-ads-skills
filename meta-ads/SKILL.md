---
name: meta-ads
description: Operación del Meta Ads CLI (`meta`) ya instalado. Úsalo cuando el usuario quiera listar/crear/actualizar campañas, ad sets, ads, creatives, querys de insights con filtros y breakdowns, o manejar catálogos y datasets de Meta. Incluye recipes (reporte diario de spend/CTR/conversions, crear campaña en PAUSED para A/B, audit de cuenta, automatización con jq), patrones de output (table/json/plain) y **capacidades avanzadas vía el SDK `facebook-business` incluido**: segmentación (intereses, edad, género, públicos), anuncios de **video** (subida resumable + creativo de video) y **cruce entre portafolios** (pautar en una cuenta usando la Página/Instagram de otra) — todo lo que el CLI por sí solo no hace. Si el CLI aún no está instalado, redirige al skill `meta-ads-setup`. Triggers: "meta ads campaign list/create", "insights de mi cuenta meta", "crear campaña meta", "reporte de ads", "spend de la última semana", "ROAS de campaña X", "crear ad creative", "listar adsets meta", "segmentar por intereses", "poner intereses/edad/género en el adset", "cómo segmentar en meta ads", "targeting detallado", "anuncio de video meta", "subir video a meta ads", "usar la página/instagram de otra cuenta", "anuncio cruzado entre portafolios".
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

## Anuncios de video y cruce entre portafolios (vía SDK)

El CLI crea creatives **solo con imagen** (`--image`). Para **video ads**, y para usar la **Página/Instagram de otro portafolio**, se usa el SDK/Graph con el mismo `$PY` de la sección anterior.

👉 **Script completo de punta a punta** (sube video + crea campaña→conjunto→creativo→anuncio, con opción de cruce): **`reference/anuncio_video_cruzado.py`**. Edita el CONFIG del inicio y corre `set -a && source ~/.env-meta-ads && set +a && $PY reference/anuncio_video_cruzado.py`. Aquí las 3 piezas clave:

### A. Subir un video grande (resumable — el método simple da error 413)

```python
import os, requests
TOKEN=os.environ["ACCESS_TOKEN"]; ACCT=os.environ["AD_ACCOUNT_ID"]; PATH="/mnt/c/.../video.mp4"; V="v21.0"
size=os.path.getsize(PATH); base=f"https://graph.facebook.com/{V}/{ACCT}/advideos"
r=requests.post(base, data={"upload_phase":"start","file_size":size,"access_token":TOKEN}).json()
sid, vid = r["upload_session_id"], r["video_id"]; start, end = int(r["start_offset"]), int(r["end_offset"])
with open(PATH,"rb") as f:
    while start<end:
        f.seek(start); chunk=f.read(end-start)
        rr=requests.post(base, data={"upload_phase":"transfer","upload_session_id":sid,"start_offset":start,"access_token":TOKEN},
                         files={"video_file_chunk":("c",chunk,"application/octet-stream")}).json()
        start, end = int(rr["start_offset"]), int(rr["end_offset"])
requests.post(base, data={"upload_phase":"finish","upload_session_id":sid,"access_token":TOKEN})
print("VIDEO_ID:", vid)   # luego espera status.video_status=="ready" y saca miniatura de /{vid}/thumbnails
```

### B. Creativo de video (identidad Página + Instagram)

```python
story = {"page_id": PAGE_ID, "instagram_user_id": IG_ID,   # ← instagram_user_id, NO instagram_actor_id
    "video_data": {"video_id": VIDEO_ID, "image_url": THUMB, "message": "Tu copy...",
        "call_to_action": {"type": "SIGN_UP", "value": {"link": "https://tu-landing.com/"}}}}
# POST /act_X/adcreatives  {name, object_story_spec: json.dumps(story)}
```
El IG de la Página se obtiene con `GET /{PAGE_ID}?fields=connected_instagram_account` (usando el **Page Token**).

### C. Usar la Página/Instagram de OTRO portafolio (anuncio cruzado)

**Por qué falla por defecto:** el usuario de sistema `ads-cli` solo ve los activos **asignados en su propio negocio**. Si la Página/IG viven en otro portafolio, no las ve (tu usuario-persona sí, por eso en la UI del Administrador de Anuncios **a ti** sí te aparecen). Solución: compartir + asignar esos activos al sistema del negocio que va a pautar.

```python
# 1) Page Access Token (con el token del portafolio DUEÑO de la página)
#    GET /{PAGE}?fields=access_token  ->  PAGE_TOKEN
# 2) Compartir la página al negocio destino  (usar PAGE_TOKEN; con user token da error #190)
#    POST /{PAGE}/agencies      {business:<BIZ_DESTINO>, permitted_tasks:["ADVERTISE","ANALYZE"]}
# 3) Asignar la página al usuario de sistema del destino  (token admin del destino)
#    POST /{PAGE}/assigned_users {user:<SYSTEM_USER_ID>, tasks:["ADVERTISE"]}
# 4) Verificar:  GET /{AD_ACCOUNT}/promote_pages   -> ya debe listar la página
```
**Requisito del Instagram:** debe estar **conectado a la Página como cuenta profesional** (se hace una vez en la UI: Business Suite → Página → Cuentas vinculadas → Instagram). Una vez la Página está compartida, su IG viaja con ella para anunciar.

### Gotchas (anuncios avanzados)

| Síntoma | Fix |
|---|---|
| Video `413 Payload Too Large` | Subida resumable por fases (script A), no el POST simple |
| `special_ad_categories is required` / `is_adset_budget_sharing_enabled` | Pásalos en la campaña: `special_ad_categories=[]` y `is_adset_budget_sharing_enabled=false` |
| `This method must be called with a Page Access Token` (#190) | Usa **Page Token** para `/agencies`, no el user token |
| `instagram_actor_id must be a valid Instagram account id` | Usa **`instagram_user_id`** en el `object_story_spec` |
| La Página de otro portafolio no aparece en `promote_pages` | Falta compartir (agencies) **y** asignar al system user |
| El creativo no muestra el IG correcto | El IG debe estar conectado a esa Página; verifica con `connected_instagram_account` |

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
