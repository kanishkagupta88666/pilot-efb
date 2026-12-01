"""Read-only preservation baseline for the integrated demonstration.

    baseline.py capture   write baseline.json (refuses to overwrite)
    baseline.py verify    compare the current state with baseline.json

Run it through demo.sh (./demo.sh baseline-capture, ./demo.sh verify), which passes
the locations below. Reads only: the Team B database, the package store, and Team A's
packages list through the consumer token (read from its 0600 file, never printed).

  DEMO_TEAMB_BACKEND  Team B backend folder (default: <repository>/backend)
  DEMO_TOKEN_FILE     consumer token file (default: <workspace>/team-a-local/secrets/team-b-efb.token)
  DEMO_BASELINE       baseline file, kept outside the repository
                      (default: <workspace>/team-a-local/demo-control/baseline.json)
  DEMO_TEAMA_URL      Team A back end (default: http://127.0.0.1:8000)
"""
import hashlib, json, os, sys, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]                     # docs/integrated-setup/demo-control -> repository root
WORKSPACE = REPO.parent
BACKEND = Path(os.environ.get("DEMO_TEAMB_BACKEND") or REPO / "backend")
TOKEN_FILE = Path(os.environ.get("DEMO_TOKEN_FILE") or WORKSPACE / "team-a-local" / "secrets" / "team-b-efb.token")
OUT = Path(os.environ.get("DEMO_BASELINE") or WORKSPACE / "team-a-local" / "demo-control" / "baseline.json")
TEAMA_URL = (os.environ.get("DEMO_TEAMA_URL") or "http://127.0.0.1:8000").rstrip("/")

sys.path.insert(0, str(BACKEND))
os.chdir(BACKEND)
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings")
import django  # noqa: E402
django.setup()
from django.conf import settings  # noqa: E402
from documents.models import Annotation, AuditEvent, DocumentNode, DocumentVersion  # noqa: E402
from udl_integration.models import PublishEvent, ReleasedPackage  # noqa: E402


def store_files():
    root = Path(settings.UDL_STORE_DIR)
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(root.rglob("*")) if p.is_file()}


def team_a_deliveries():
    token = TOKEN_FILE.read_text().strip()
    req = urllib.request.Request(f"{TEAMA_URL}/api/public/packages/", headers={"Authorization": f"Bearer {token}"})
    with urllib.request.urlopen(req, timeout=10) as r:
        return {str(p["revisionId"]): p["deliveredAt"] for p in json.load(r)["packages"]}


def snapshot():
    return {
        "revisions": {f"{v.document_id}:{v.revision}": [v.effective_date.isoformat(), v.ingested_at.isoformat(),
                      (v.metadata.get("udl") or {}).get("packageSha256")] for v in DocumentVersion.objects.all()},
        "nodes": DocumentNode.objects.count(),
        "packages": {str(r.revision_id): [r.status, r.source, str(r.installed_at), str(r.acknowledged_at), r.package_sha256]
                     for r in ReleasedPackage.objects.all()},
        "annotations": {str(a.pk): [a.owner, a.document_id, a.revision, a.node_id, a.kind, a.deleted] for a in Annotation.objects.all()},
        "publishEvents": PublishEvent.objects.count(),
        "auditEvents": AuditEvent.objects.count(),
        "store": store_files(),
        "teamA_deliveredAt": team_a_deliveries(),
    }


def summary(s):
    return (f"{len(s['revisions'])} revisions, {s['nodes']} nodes, {len(s['packages'])} package records, "
            f"{len(s['annotations'])} annotations, {s['publishEvents']} publish events, {s['auditEvents']} audit events, "
            f"{len(s['store'])} stored files, {sum(1 for v in s['teamA_deliveredAt'].values() if v)} Team A deliveries")


def main(cmd):
    now = snapshot()
    if cmd == "capture":
        if OUT.exists():
            sys.exit(f"{OUT} exists; not overwriting. Use verify.")
        OUT.parent.mkdir(parents=True, exist_ok=True)
        OUT.write_text(json.dumps(now, indent=1, sort_keys=True))
        os.chmod(OUT, 0o600)
        print("baseline captured:", summary(now))
        return
    base = json.loads(OUT.read_text())
    problems = []
    for key in ("revisions", "packages", "store", "teamA_deliveredAt"):  # must be identical
        for k in sorted(set(base[key]) | set(now[key])):
            if base[key].get(k) != now[key].get(k):
                problems.append(f"{key}[{k}]: baseline {base[key].get(k)} now {now[key].get(k)}")
    if now["nodes"] != base["nodes"]:
        problems.append(f"nodes: baseline {base['nodes']} now {now['nodes']}")
    missing = set(base["annotations"]) - set(now["annotations"])  # may grow, must not lose
    if missing:
        problems.append(f"annotations lost: {sorted(missing)}")
    for key in ("publishEvents", "auditEvents"):  # may grow during the demo, must not shrink
        if now[key] < base[key]:
            problems.append(f"{key} decreased: {base[key]} -> {now[key]}")
    print("baseline:", summary(base))
    print("now:     ", summary(now))
    print("PRESERVED: every revision, package record, stored file and Team A delivery is unchanged"
          if not problems else "DIFFERENCES:\n  " + "\n  ".join(problems))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "verify")
