import json, os, sys, urllib.request, urllib.error
TOKEN=os.environ["GITHUB_TOKEN"]
REPO="tu134186/BuildEye4"
def api(path):
    req=urllib.request.Request("https://api.github.com"+path)
    req.add_header("Authorization","Bearer "+TOKEN); req.add_header("Accept","application/vnd.github+json")
    req.add_header("User-Agent","be4")
    with urllib.request.urlopen(req,timeout=60) as r: return json.loads(r.read())

arts=api(f"/repos/{REPO}/actions/artifacts?per_page=10")["artifacts"]
cands=[a for a in arts if a["name"]=="BuildEye-ipa"]
cands.sort(key=lambda a: a["created_at"], reverse=True)
art=cands[0]
print("artifact", art["id"], art["size_in_bytes"], art["expired"])
url=f"https://api.github.com/repos/{REPO}/actions/artifacts/{art['id']}/zip"
req=urllib.request.Request(url)
req.add_header("Authorization","Bearer "+TOKEN)
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*a,**k): return None
op=urllib.request.build_opener(NoRedirect)
try:
    r=op.open(req,timeout=60)
    data=r.read()
except urllib.error.HTTPError as e:
    if e.code in (301,302,303,307,308):
        loc=e.headers["Location"]
        with urllib.request.urlopen(loc,timeout=300) as r: data=r.read()
    else:
        raise
open("artifact.zip","wb").write(data)
print("downloaded", len(data))
