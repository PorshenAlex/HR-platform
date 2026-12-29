"""Detect stale agent guidance across edits, clean checkouts and branch switches."""

from collections import defaultdict
from hashlib import sha256
import json
import os
from pathlib import Path
import tempfile

from agent_context import PACKAGES, ROOT, ROUTES, guide, owner, reference, tests

STATE = ROOT / "Docs/AgentState.json"


def digest(value):
    data = json.dumps(value, ensure_ascii=False, sort_keys=True).encode("utf-8")
    return sha256(data).hexdigest()[:24]


def sources():
    """Include new files even before git add. Ignore build products and local settings."""
    for directory, folders, files in os.walk(ROOT):
        folders[:] = [f for f in folders if not f.startswith(".") and
                      f not in {"Vendor", "DerivedData", "xcuserdata", "__pycache__"}]
        for file in files:
            path = (Path(directory) / file).relative_to(ROOT)
            if path.suffix == ".swift" or (path.parts[0] == "Scripts" and path.suffix == ".py"):
                yield path


def documents(path, anchor):
    # A shared handbook only affects the route referring to the edited section.
    text = (ROOT / path).read_text(encoding="utf-8")
    if anchor and path.suffix == ".md":
        lines = text.splitlines()
        start = next((i for i, line in enumerate(lines) if anchor in line), None)
        if start is None:
            raise ValueError(f"Обнови якорь {path}#{anchor}")
        level = len(lines[start]) - len(lines[start].lstrip("#"))
        if level:
            end = next((i for i in range(start + 1, len(lines))
                        if lines[i].startswith("#") and len(lines[i].split()[0]) <= level), len(lines))
            return "\n".join(lines[start:end])
    return text


def snapshot(only=None):
    selected = set(ROUTES if only is None else only)
    watched = defaultdict(set)
    guidance = {}
    for name in selected:
        route = ROUTES[name]
        handbook = guide(name)
        refs = route["read"] + ([handbook] if handbook else [])
        docs = {}
        for ref in refs:
            path, anchor = reference(name, ref)
            if path.suffix == ".md":
                docs[ref] = documents(path, anchor)
            else:
                watched[path].add(name)
        guidance[name] = digest([route["flow"], refs, tests(name), docs])

    # A cross-package scenario supplements the owning package. Both must be reviewed.
    for path in sources():
        topic = owner(str(path))
        if topic in ROUTES:
            watched[path].add(topic)
        for name, package in PACKAGES.items():
            if (ROOT / path).is_relative_to(package):
                watched[path].add(name)
        if only is None and not watched[path]:
            raise ValueError(f"{path}: добавь маршрут и правило owner в Scripts/agent_context.py")

    contents = defaultdict(dict)
    for path, names in watched.items():
        relevant = names & selected
        if not relevant:
            continue
        file = ROOT / path
        if file.is_symlink() or not file.is_file():
            raise ValueError(f"Проверь исходный файл {path}")
        fingerprint = digest(file.read_text(encoding="utf-8"))
        for name in relevant:
            contents[name][str(path)] = fingerprint
    return {name: {"source": digest(contents[name]), "guide": guidance[name]} for name in selected}


def pending(previous, current):
    changes = {}
    for name in sorted(previous.keys() | current.keys()):
        if name not in current:
            changes[name] = "удалена тема"
        elif name not in previous:
            changes[name] = "новая тема"
        elif previous[name]["guide"] != current[name]["guide"]:
            changes[name] = "изменено описание"
        elif previous[name]["source"] != current[name]["source"]:
            changes[name] = "проверь поведение и описание"
    return changes


def read_state():
    return json.loads(STATE.read_text(encoding="utf-8")) if STATE.exists() else {}


def stale_topics(selected):
    previous = {name: entry for name, entry in read_state().items() if name in selected}
    return pending(previous, snapshot(only=selected))


def review(topics=(), unchanged=None):
    previous = read_state()
    current = snapshot()
    changes = pending(previous, current)
    if unchanged is not None and (len(topics) != 1 or not unchanged.strip() or len(unchanged) > 180):
        raise ValueError("--unchanged требует одну тему и краткую причину (до 180 символов)")
    if not topics:
        if changes:
            report = "\n".join(f"  {name} · {why}" for name, why in changes.items())
            raise ValueError(f"Сверь harness с кодом:\n{report}\n"
                             "Обнови Docs/AgentRoutes.json или руководство, затем Scripts/agent.py review <темы>. "
                             "См. Docs/Agents.md.")
        return

    updated = dict(previous)
    for name in topics:
        if name not in changes:
            raise ValueError(f"{name}: тема отсутствует или уже проверена")
        if name not in current:
            del updated[name]
            continue
        entry = current[name]
        if previous.get(name, {}).get("guide") == entry["guide"]:
            if unchanged is None:
                raise ValueError(f"{name}: описание осталось прежним. Обнови его или объясни "
                                 "сохранение контракта через --unchanged 'причина'.")
            entry["unchanged"] = unchanged.strip()
        updated[name] = entry

    # Only the requested topics are acknowledged. Write nothing on partial validation failure.
    with tempfile.NamedTemporaryFile("w", dir=STATE.parent, encoding="utf-8", delete=False) as out:
        json.dump(updated, out, sort_keys=True, ensure_ascii=False, indent=2)
        out.write("\n")
    os.replace(out.name, STATE)
    print("Сверено:", ", ".join(topics))
    remaining = sorted(changes.keys() - set(topics))
    if remaining:
        print("Осталось проверить:", ", ".join(remaining))
