#!/usr/bin/env python
"""
Anuncio de VIDEO de punta a punta con el SDK/Graph de Meta — incluye el caso
"cruzado": pautar en la cuenta de anuncios de UN portafolio usando la Pagina de
Facebook + Instagram de OTRO portafolio.

Por que existe este script:
  - El CLI `meta` NO crea creatives de video (solo --image) ni segmenta mas alla
    del pais, ni comparte activos entre portafolios. Todo eso se hace aqui, con
    el mismo Python que trae el CLI:
        PY=~/.local/share/uv/tools/meta-ads/bin/python
    Corre:  set -a && source ~/.env-meta-ads && set +a && $PY anuncio_video_cruzado.py

Todo se crea en PAUSED (no gasta). Revisa en el Administrador de Anuncios antes
de activar.
"""
import os, time, requests

V = "v21.0"

# ==========================================================================
# CONFIG — edita esto
# ==========================================================================
TOKEN     = os.environ["ACCESS_TOKEN"]      # token del portafolio que PAUTA (ej. Libertad)
AD_ACCT   = os.environ["AD_ACCOUNT_ID"]     # act_... donde se crea el anuncio
VIDEO_PATH= "/mnt/c/ruta/a/tu/video.mp4"    # ruta al video (en WSL: /mnt/c/...)
LANDING   = "https://tu-landing.com/"       # destino del anuncio
PIXEL_ID  = "0000000000000000"              # pixel para conversiones (dataset list)
EVENT     = "LEAD"                           # evento estandar a optimizar
COUNTRIES = ["CO", "MX", "PE", "EC", "CL", "AR"]
AGE_MIN, AGE_MAX = 25, 55
DAILY_BUDGET_CENTS = 2000                    # 2000 = $20.00
BID_CAP_CENTS      = 1500                     # la cuenta suele exigir tope; alto ~ no restringe
MESSAGE   = "Aprende a usar la IA para multiplicar las ventas de tu negocio."
CTA       = "SIGN_UP"

PAGE_ID   = "1111111111"                     # Pagina de Facebook a usar como identidad
IG_ID     = "1782..."                        # Instagram (connected_instagram_account de la pagina)

# --- Cruce entre portafolios (opcional) ---
# Si la Pagina/IG viven en OTRO portafolio, ponlos aqui para compartirlos primero.
DO_CROSS_SHARE = False
OWNER_TOKEN    = os.environ.get("OWNER_TOKEN", "")   # token admin del portafolio DUENO de la pagina
DEST_BUSINESS_ID = "735..."                          # business que PAUTA (destino)
DEST_SYSTEM_USER_ID = "122..."                       # usuario de sistema del destino (GET /me con TOKEN)


def api(path, token, data=None, method="GET", files=None):
    url = f"https://graph.facebook.com/{V}/{path}"
    if method == "GET":
        p = {"access_token": token, **(data or {})}
        r = requests.get(url, params=p)
    else:
        r = requests.post(url, data={**(data or {}), "access_token": token}, files=files)
    j = r.json()
    if isinstance(j, dict) and j.get("error"):
        raise RuntimeError(j["error"].get("error_user_msg") or j["error"].get("message"))
    return j


# ==========================================================================
# 1) (Opcional) Compartir Pagina + IG de otro portafolio al negocio que pauta
# ==========================================================================
def cross_share():
    # Page Access Token (con el token del DUENO de la pagina)
    pt = api(PAGE_ID, OWNER_TOKEN, {"fields": "access_token"})["access_token"]
    # Compartir la pagina al negocio destino (OJO: requiere Page Token, no user token)
    api(f"{PAGE_ID}/agencies", pt,
        {"business": DEST_BUSINESS_ID, "permitted_tasks": '["ADVERTISE","ANALYZE"]'}, "POST")
    # Asignar la pagina al usuario de sistema del destino (token admin del destino)
    api(f"{PAGE_ID}/assigned_users", TOKEN,
        {"user": DEST_SYSTEM_USER_ID, "tasks": '["ADVERTISE"]'}, "POST")
    print("Pagina compartida y asignada. promote_pages:",
          [p["name"] for p in api(f"{AD_ACCT}/promote_pages", TOKEN, {"fields": "id,name"})["data"]])
    # El IG conectado a la pagina viaja con ella; su id:
    ig = api(PAGE_ID, pt, {"fields": "connected_instagram_account"}).get("connected_instagram_account", {})
    print("IG conectado a la pagina:", ig.get("id"))


# ==========================================================================
# 2) Subir el video (resumable / por partes — el metodo simple da 413)
# ==========================================================================
def upload_video():
    size = os.path.getsize(VIDEO_PATH)
    base = f"https://graph.facebook.com/{V}/{AD_ACCT}/advideos"
    r = requests.post(base, data={"upload_phase": "start", "file_size": size, "access_token": TOKEN}).json()
    sid, vid = r["upload_session_id"], r["video_id"]
    start, end = int(r["start_offset"]), int(r["end_offset"])
    with open(VIDEO_PATH, "rb") as f:
        while start < end:
            f.seek(start); chunk = f.read(end - start)
            rr = requests.post(base, data={"upload_phase": "transfer", "upload_session_id": sid,
                                           "start_offset": start, "access_token": TOKEN},
                               files={"video_file_chunk": ("c", chunk, "application/octet-stream")}).json()
            start, end = int(rr["start_offset"]), int(rr["end_offset"])
    requests.post(base, data={"upload_phase": "finish", "upload_session_id": sid, "access_token": TOKEN})
    # esperar procesamiento + miniatura
    thumb = None
    for _ in range(18):
        st = api(vid, TOKEN, {"fields": "status"}).get("status", {}).get("video_status")
        if st == "ready":
            th = api(f"{vid}/thumbnails", TOKEN, {"fields": "uri,is_preferred"}).get("data", [])
            thumb = next((t["uri"] for t in th if t.get("is_preferred")), th[0]["uri"] if th else None)
            break
        time.sleep(10)
    print("VIDEO_ID:", vid, "| miniatura:", bool(thumb))
    return vid, thumb


# ==========================================================================
# 3) Campaña -> Conjunto -> Creativo -> Anuncio (todo PAUSED)
# ==========================================================================
def build_ad(video_id, thumb):
    camp = api(f"{AD_ACCT}/campaigns", TOKEN, {
        "name": "Anuncio video - PAUSED", "objective": "OUTCOME_LEADS", "status": "PAUSED",
        "special_ad_categories": "[]", "is_adset_budget_sharing_enabled": "false"}, "POST")["id"]

    import json
    targeting = {"geo_locations": {"countries": COUNTRIES}, "age_min": AGE_MIN, "age_max": AGE_MAX,
                 "targeting_automation": {"advantage_audience": 0}}
    adset = api(f"{AD_ACCT}/adsets", TOKEN, {
        "name": "Conjunto - PAUSED", "campaign_id": camp,
        "optimization_goal": "OFFSITE_CONVERSIONS", "billing_event": "IMPRESSIONS",
        "bid_amount": str(BID_CAP_CENTS), "daily_budget": str(DAILY_BUDGET_CENTS), "status": "PAUSED",
        "promoted_object": json.dumps({"pixel_id": PIXEL_ID, "custom_event_type": EVENT}),
        "targeting": json.dumps(targeting)}, "POST")["id"]

    video_data = {"video_id": video_id, "message": MESSAGE,
                  "call_to_action": {"type": CTA, "value": {"link": LANDING}}}
    if thumb:
        video_data["image_url"] = thumb
    # CLAVE: instagram_user_id (NO instagram_actor_id, que da error de id invalido)
    story = {"page_id": PAGE_ID, "instagram_user_id": IG_ID, "video_data": video_data}
    creative = api(f"{AD_ACCT}/adcreatives", TOKEN,
                   {"name": "Creativo video", "object_story_spec": json.dumps(story)}, "POST")["id"]

    ad = api(f"{AD_ACCT}/ads", TOKEN, {
        "name": "Anuncio", "adset_id": adset,
        "creative": json.dumps({"creative_id": creative}), "status": "PAUSED"}, "POST")["id"]
    print(f"OK -> Campaign {camp} | AdSet {adset} | Creative {creative} | Ad {ad}")


if __name__ == "__main__":
    if DO_CROSS_SHARE:
        cross_share()
    vid, thumb = upload_video()
    build_ad(vid, thumb)
