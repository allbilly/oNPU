#!/usr/bin/env python3
"""Fetch every pinned checkpoint from its manifest and verify the sha256.

Usage:  python3 fetch.py [--dir models] [--check-only]

Reads ./manifests/*.json (the download receipts committed with this repo), resolves
`repo` or `gguf_repo` + `revision` + `filename`, downloads into --dir, and compares the
resulting sha256 against `expected_sha256` or `sha256`. Nothing is downloaded twice, and
nothing is trusted before the hash matches.

Why this exists: the tinygrad fork ships the engine, not the models. Without the pinned
repo+revision+sha256 a third party cannot prove they loaded the same bytes we benchmarked,
which is the whole R1 "same weights source" requirement.
"""
import argparse, datetime, hashlib, json, os, pathlib, sys, urllib.request

HF = "https://huggingface.co/{repo}/resolve/{rev}/{fn}?download=true"

def sha256_of(path: pathlib.Path, chunk: int = 1 << 22) -> str:
  h = hashlib.sha256()
  with path.open("rb") as f:
    while block := f.read(chunk):
      h.update(block)
  return h.hexdigest()

def load_manifests(root: pathlib.Path) -> list[dict]:
  out = []
  for p in sorted((root / "manifests").glob("*.json")):
    d = json.loads(p.read_text())
    repo = d.get("repo") or d.get("gguf_repo")
    want = d.get("expected_sha256") or d.get("sha256")
    fn = d.get("filename")
    rev = d.get("revision")
    if not (repo and fn and rev and want):
      print(f"SKIP  {p.name}: not a fetchable checkpoint manifest "
            f"(repo={bool(repo)} filename={bool(fn)} revision={bool(rev)} sha256={bool(want)})")
      continue
    out.append({"name": p.stem, "repo": repo, "rev": rev, "filename": fn,
                "sha256": want, "bytes": d.get("expected_bytes") or d.get("bytes")})
  return out

def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--dir", default="models")
  ap.add_argument("--check-only", action="store_true", help="verify already-present files only")
  a = ap.parse_args()
  root = pathlib.Path(__file__).resolve().parent
  dest = root / a.dir
  dest.mkdir(parents=True, exist_ok=True)

  items = load_manifests(root)
  print(f"{len(items)} fetchable checkpoint(s)\n")
  ok = bad = missing = 0
  for it in items:
    target = dest / it["filename"]
    if target.exists():
      got = sha256_of(target)
      if got == it["sha256"]:
        print(f"OK    {it['name']:24s} {it['filename']}"); ok += 1
      else:
        print(f"BAD   {it['name']:24s} sha256 mismatch\n      want {it['sha256']}\n      got  {got}"); bad += 1
      continue
    if a.check_only:
      print(f"MISS  {it['name']:24s} -> {HF.format(repo=it['repo'], rev=it['rev'], fn=it['filename'])}")
      missing += 1
      continue
    url = HF.format(repo=it["repo"], rev=it["rev"], fn=it["filename"])
    print(f"GET   {it['name']:24s} {url}")
    tmp = target.with_suffix(target.suffix + ".part")
    try:
      with urllib.request.urlopen(url) as r, tmp.open("wb") as f:
        while block := r.read(1 << 22):
          f.write(block)
    except Exception as exc:                     # noqa: BLE001 - report and continue
      print(f"FAIL  {it['name']}: {exc}"); tmp.unlink(missing_ok=True); missing += 1; continue
    got = sha256_of(tmp)
    if got != it["sha256"]:
      print(f"FAIL  {it['name']}: sha256 mismatch\b      want {it['sha256']}\n      got  {got}")
      tmp.unlink(missing_ok=True); bad += 1; continue
    tmp.rename(target); print(f"OK    {it['name']}"); ok += 1

  print(f"\nsummary: {ok} verified, {bad} bad, {missing} missing/unfetched")
  return 0 if bad == 0 else 1

if __name__ == "__main__":
  sys.exit(main())
