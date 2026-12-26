"""Uploads the model kit, writes its asset id, builds the place and publishes it through Roblox Open Cloud.
Authentication: send no key from here. The environment's network proxy adds x-api-key for apis.roblox.com,
or set ROBLOX_API_KEY when running on your own computer.
usage: python tools/publish.py kit <creatorUserId> | python tools/publish.py place <placeId>  (replaces what is in that place)"""
import json, os, re, subprocess, sys, time, urllib.error, urllib.request, uuid
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = os.environ.get("ROBLOX_API", "https://apis.roblox.com")
def call(method, url, body=None, ctype=None):
    h = {"User-Agent": "wickfall-publish"}
    if ctype: h["Content-Type"] = ctype
    if os.environ.get("ROBLOX_API_KEY"): h["x-api-key"] = os.environ["ROBLOX_API_KEY"]
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data=body, method=method, headers=h), timeout=120) as r: return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e: sys.exit(f"Roblox refused ({e.code}): {e.read().decode()[:500]}")
def send(method, url, request, path, name, mime):
    """Multipart upload, then wait for Roblox to finish processing it."""
    b = uuid.uuid4().hex; data = open(path, "rb").read()
    body = f'--{b}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(request)}\r\n--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="{name}"\r\nContent-Type: {mime}\r\n\r\n'.encode() + data + f"\r\n--{b}--\r\n".encode()
    op = call(method, url, body, f"multipart/form-data; boundary={b}"); where = op["path"]
    for _ in range(60):
        if op.get("done"): break
        time.sleep(2); op = call("GET", f"{API}/assets/v1/{where}")
    if op.get("error") or not op.get("response"): sys.exit(f"Upload did not finish: {op}")
    return op["response"]
def kit(user):
    r = send("POST", f"{API}/assets/v1/assets", {"assetType": "Model", "displayName": "Wickfall model kit", "description": "Original models for Wickfall", "creationContext": {"creator": {"userId": user}}}, f"{ROOT}/art/wickfall.glb", "wickfall.glb", "model/gltf-binary")
    aid = r.get("assetId") or r["path"].split("/")[-1]; p = f"{ROOT}/src/shared/AssetIds.luau"; s = open(p).read()
    open(p, "w").write(re.sub(r"kit = \d+", f"kit = {aid}", s)); print("kit asset", aid)
def place(pid):
    subprocess.run([os.environ.get("ROJO", "rojo"), "build", ROOT, "-o", f"{ROOT}/Wickfall.rbxl"], check=True)
    r = send("PATCH", f"{API}/assets/v1/assets/{pid}", {"assetId": int(pid), "assetType": "Place", "published": True}, f"{ROOT}/Wickfall.rbxl", "Wickfall.rbxl", "application/octet-stream")
    print("published version", r.get("revisionId"), "live:", r.get("isPublished"))
if __name__ == "__main__": {"kit": kit, "place": place}[sys.argv[1]](*sys.argv[2:])
