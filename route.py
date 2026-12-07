"""스킬·역할 찾기 (표준 라이브러리만).

사용:
  python route.py 휴면            # 키워드로 관련 스킬·역할을 점수순으로
  python route.py upload photo    # 여러 단어 가능
  python route.py --list          # 전체 목록
  python route.py --rebuild       # agents/·skills/ 를 읽어 registry.json 다시 생성
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).parent
REG = ROOT / "registry.json"


def parse_front(path: Path):
    text = path.read_text(encoding="utf-8")
    m = re.match(r"^---\n(.*?)\n---\n(.*)$", text, re.S)
    meta, body = {}, text
    if m:
        for line in m.group(1).splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                meta[k.strip()] = v.strip()
        body = m.group(2)
    heads = " ".join(re.findall(r"^#+ (.*)$", body, re.M))
    return meta, heads, body


def rebuild():
    data = {"agents": [], "skills": []}
    for p in sorted((ROOT / "agents").glob("*.md")):
        meta, heads, body = parse_front(p)
        data["agents"].append({"id": meta.get("name", p.stem), "description": meta.get("description", ""),
                               "path": str(p.relative_to(ROOT)), "keywords": heads, "text": body})
    for p in sorted((ROOT / "skills").glob("*/SKILL.md")):
        meta, heads, body = parse_front(p)
        data["skills"].append({"id": meta.get("name", p.parent.name), "description": meta.get("description", ""),
                               "path": str(p.relative_to(ROOT)), "keywords": heads, "text": body})
    REG.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"registry.json: agents {len(data['agents'])}, skills {len(data['skills'])}")


def search(terms):
    data = json.loads(REG.read_text(encoding="utf-8"))
    terms = [t.lower() for t in terms]
    for kind in ("skills", "agents"):
        scored = []
        for x in data[kind]:
            score = 0
            for t in terms:
                score += 5 * x["id"].lower().count(t)
                score += 3 * x["description"].lower().count(t)
                score += 2 * x["keywords"].lower().count(t)
                score += min(x.get("text", "").lower().count(t), 5)
            if score:
                scored.append((score, x))
        scored.sort(key=lambda s: -s[0])
        print(f"\n[{kind}]")
        if not scored:
            print("  (없음)")
        for score, x in scored[:6]:
            print(f"  {score:>3}  {x['id']:<32} {x['path']}")
            print(f"       {x['description'][:110]}")


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return
    if args[0] == "--rebuild" or not REG.exists():
        rebuild()
        if args[0] == "--rebuild":
            return
    if args[0] == "--list":
        data = json.loads(REG.read_text(encoding="utf-8"))
        for kind in ("agents", "skills"):
            print(f"\n[{kind}]")
            for x in data[kind]:
                print(f"  {x['id']:<32} {x['description'][:80]}")
        return
    search(args)


if __name__ == "__main__":
    main()
