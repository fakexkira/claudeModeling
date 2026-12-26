"""Uploads the model kit, writes its asset id, builds the place and publishes it through Roblox Open Cloud.
Authentication: send no key from here. The environment's network proxy adds x-api-key for apis.roblox.com,
or set ROBLOX_API_KEY when running on your own computer.
usage: python tools/publish.py kit <creatorUserId> | python tools/publish.py place <universeId> <placeId>"""
import json, os, re, subprocess, sys, time, urllib.request, uuid
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://apis.roblox.com"
def call(method, url, body=None, ctype=None):
    h = {"User-Agent": "wickfall-publish"}
    if ctype: h["Content-Type"] = ctype
    if os.environ.get("ROBLOX_API_KEY"): h["x-api-key"] = os.environ["ROBLOX_API_KEY"]
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data=body, method=method, headers=h), timeout=120) as r: return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e: sys.exit(f"Roblox refused ({e.code}): {e.read().decode()[:500]}")
def kit(user):
    b = uuid.uuid4().hex; glb = open(f"{ROOT}/art/wickfall.glb", "rb").read()
    meta = json.dumps({"assetType": "Model", "displayName": "Wickfall model kit", "description": "Original models for Wickfall", "creationContext": {"creator": {"userId": user}}})
    body = f'--{b}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{meta}\r\n--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="wickfall.glb"\r\nContent-Type: model/gltf-binary\r\n\r\n'.encode() + glb + f"\r\n--{b}--\r\n".encode()
    op = call("POST", f"{API}/assets/v1/assets", body, f"multipart/form-data; boundary={b}")
    for _ in range(40):
        if op.get("done"): break
        time.sleep(3); op = call("GET", f"{API}/assets/v1/{op['path']}")
    if not op.get("response"): sys.exit(f"Upload did not finish: {op}")
    aid = op["response"]["assetId"]; p = f"{ROOT}/src/shared/AssetIds.luau"; s = open(p).read()
    open(p, "w").write(re.sub(r"kit = \d+", f"kit = {aid}", s)); print("kit asset", aid)
def place(universe, pid):
    subprocess.run([os.environ.get("ROJO", "rojo"), "build", ROOT, "-o", f"{ROOT}/Wickfall.rbxl"], check=True)
    print(call("POST", f"{API}/universes/v1/{universe}/places/{pid}/versions?versionType=Published", open(f"{ROOT}/Wickfall.rbxl", "rb").read(), "application/octet-stream"))
{"kit": kit, "place": place}[sys.argv[1]](*sys.argv[2:])
