import json, os, sys, time, urllib.request

TOKEN=os.environ["GITHUB_TOKEN"]
REPO=sys.argv[1] if len(sys.argv)>1 else "tu134186/BuildEye4"
def api(path):
    req=urllib.request.Request("https://api.github.com"+path)
    req.add_header("Authorization","Bearer "+TOKEN)
    req.add_header("Accept","application/vnd.github+json")
    req.add_header("User-Agent","BuildEye4-CI")
    with urllib.request.urlopen(req,timeout=60) as r:
        return json.loads(r.read())

runs=api(f"/repos/{REPO}/actions/runs?per_page=3").get("workflow_runs",[])
for r in runs:
    print(r["id"], r["name"], r["status"], r["conclusion"], r["head_sha"][:7], r["created_at"])
if runs:
    run=runs[0]
    jobs=api(f"/repos/{REPO}/actions/runs/{run['id']}/jobs").get("jobs",[])
    for j in jobs:
        print("JOB", j["id"], j["status"], j["conclusion"])
        for s in j.get("steps",[]):
            print("  ", s["number"], s["name"], s["status"], s["conclusion"])
