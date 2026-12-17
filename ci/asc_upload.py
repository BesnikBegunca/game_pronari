"""Plotëson faqen e App Store për Pronarin përmes App Store Connect API:
versioni, përshkrimi, kategoria, linket dhe screenshot-et (nga app/screenshots/*.png).

Përdor: KID, ISS (mjedisi) dhe ~/private_keys/AuthKey_<KID>.p8.
"""
import glob
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request

import jwt
from PIL import Image

BUNDLE = "com.besnikbegunca.pronari"
VERSION = os.environ.get("VERSION", "1.0.0")
SERVER = "https://pronari-server-production.up.railway.app"
API = "https://api.appstoreconnect.apple.com"
KID, ISS = os.environ["KID"].strip(), os.environ["ISS"].strip()
KEY = open(os.path.expanduser(f"~/private_keys/AuthKey_{KID}.p8")).read()

DESCRIPTION = """Pronari is a classic property trading board game set in Kosovo. Buy towns and neighbourhoods from Dragash to Prishtina's Mother Teresa Boulevard, complete colour groups, build houses and hotels, and collect rent until your friends go bankrupt.

PLAY THE WAY YOU WANT
• Online with friends: create a room and share the 6-digit code.
• Without internet: one iPhone hosts and friends nearby join over Bluetooth / peer-to-peer Wi-Fi.
• Against bots: play alone anytime.

FULL BOARD GAME RULES
• 40 squares: 22 towns in 8 colour groups, 4 transport stations, 2 utilities, Chance and Neighbourhood Chest cards.
• Auctions, trading between players, mortgages, jail, houses and hotels.
• Quick game mode with a time limit, and adjustable house rules.

Lojë me prona në shqip, me qytetet dhe lagjet e Kosovës. Blej, ndërto dhe fito kundër shokëve!"""

KEYWORDS = "board game,property,friends,multiplayer,kosovo,shqip,dice,trading,offline,bluetooth"
PROMO = "Buy Kosovo's towns, build hotels and bankrupt your friends — online, offline or against bots."


def token():
    now = int(time.time())
    return jwt.encode({"iss": ISS, "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KID, "typ": "JWT"})


def call(method, path, body=None, raw=None, headers=None, url=None):
    h = {"Authorization": f"Bearer {token()}"} if url is None else {}
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        h["Content-Type"] = "application/json"
    if raw is not None:
        data = raw
    h.update(headers or {})
    req = urllib.request.Request(url or API + path, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req) as r:
            txt = r.read()
            return json.loads(txt) if txt else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode()[:800]
        raise RuntimeError(f"{method} {path or url} → {e.code}: {msg}")


def step(name, fn):
    try:
        fn()
        print(f"✓ {name}")
    except Exception as e:  # vazhdo me hapat e tjerë, por shëno gabimin
        print(f"::warning::{name}: {e}")


app = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE}")["data"][0]
app_id = app["id"]
print("App:", app_id)

versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
editable = [v for v in versions if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")]
if editable:
    ver = editable[0]
else:
    ver = call("POST", "/v1/appStoreVersions", {"data": {"type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": VERSION},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
ver_id = ver["id"]
print("Versioni:", ver["attributes"]["versionString"], ver["attributes"]["appStoreState"])

step("Numri i versionit dhe copyright", lambda: call("PATCH", f"/v1/appStoreVersions/{ver_id}", {"data": {
    "type": "appStoreVersions", "id": ver_id,
    "attributes": {"versionString": VERSION, "copyright": f"{time.gmtime().tm_year} Besnik Begunca"}}}))

locs = call("GET", f"/v1/appStoreVersions/{ver_id}/appStoreVersionLocalizations")["data"]
loc = locs[0]
loc_id = loc["id"]
print("Gjuha:", loc["attributes"]["locale"])

step("Përshkrimi, fjalët kyçe, linket", lambda: call("PATCH", f"/v1/appStoreVersionLocalizations/{loc_id}", {"data": {
    "type": "appStoreVersionLocalizations", "id": loc_id,
    "attributes": {"description": DESCRIPTION, "keywords": KEYWORDS, "promotionalText": PROMO,
                   "supportUrl": f"{SERVER}/support", "marketingUrl": SERVER}}}))


def app_info():
    infos = call("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    info = [i for i in infos if i["attributes"].get("appStoreState") != "READY_FOR_SALE"][0]
    call("PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "GAMES"}},
        "primarySubcategoryOne": {"data": {"type": "appCategories", "id": "GAMES_BOARD"}},
        "primarySubcategoryTwo": {"data": {"type": "appCategories", "id": "GAMES_FAMILY"}},
        "secondaryCategory": {"data": {"type": "appCategories", "id": "ENTERTAINMENT"}}}}})
    for il in call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]:
        call("PATCH", f"/v1/appInfoLocalizations/{il['id']}", {"data": {"type": "appInfoLocalizations", "id": il["id"],
            "attributes": {"subtitle": "Property game with friends", "privacyPolicyUrl": f"{SERVER}/privacy"}}})


step("Kategoria (Games → Board), subtitle, Privacy Policy URL", app_info)


def screenshots():
    files = sorted(glob.glob("app/screenshots/*.png"))
    if not files:
        raise RuntimeError("s'ka screenshot-e")
    sets = call("GET", f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets")["data"]
    sset = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
    if sset is None:
        sset = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets",
            "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
            "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}}})["data"]
    for old in call("GET", f"/v1/appScreenshotSets/{sset['id']}/appScreenshots")["data"]:
        call("DELETE", f"/v1/appScreenshots/{old['id']}")
    for f in files:
        # 6.9" (pranon 1290×2796): përshtat madhësinë.
        im = Image.open(f).convert("RGB")
        w = 1290
        h = round(im.height * w / im.width)
        im = im.resize((w, h), Image.LANCZOS)
        if h >= 2796:
            top = (h - 2796) // 2
            im = im.crop((0, top, w, top + 2796))
        else:
            canvas = Image.new("RGB", (w, 2796), (15, 23, 32))
            canvas.paste(im, (0, (2796 - h) // 2))
            im = canvas
        out = f.replace(".png", "_1290.png")
        im.save(out)
        data = open(out, "rb").read()
        name = os.path.basename(out)
        shot = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots",
            "attributes": {"fileName": name, "fileSize": len(data)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": sset["id"]}}}}})["data"]
        for op in shot["attributes"]["uploadOperations"]:
            part = data[op["offset"]: op["offset"] + op["length"]]
            hdrs = {hh["name"]: hh["value"] for hh in op.get("requestHeaders", [])}
            call(op["method"], None, raw=part, headers=hdrs, url=op["url"])
        call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {"type": "appScreenshots", "id": shot["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        print("  ↑", name)


step("Screenshot-et (iPhone 6.9\")", screenshots)
print("Gati.")
