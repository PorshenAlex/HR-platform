"""Resolve repository topics without evaluating manifests or reading build artifacts."""

import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PLATFORM = ROOT / "Packages/Platform"
PROJECT = ROOT / "Pulse.xcodeproj"
SCHEME = PROJECT / "xcshareddata/xcschemes/Pulse.xcscheme"
ROUTES = json.loads((ROOT / "Docs/AgentRoutes.json").read_text(encoding="utf-8"))
PACKAGES = {"PulsePackage": ROOT / "PulsePackage"}
PACKAGES.update({p.parent.name: p.parent for p in sorted(PLATFORM.glob("*/Package.swift"))})
MAX_CONTEXT = 2


def output(*argv):
    return subprocess.check_output(argv, cwd=ROOT, text=True)


def tests(name):
    return ROUTES[name].get("tests", [name + "Tests"])


def guide(name):
    if "guide" in ROUTES[name]:
        return ROUTES[name]["guide"]
    if name in PACKAGES and (PACKAGES[name] / "README.md").exists():
        return str((PACKAGES[name] / "README.md").relative_to(ROOT))


def reference(name, ref):
    path, _, anchor = ref.partition("#")
    base = PACKAGES[name] if path.startswith(("Sources/", "Tests/")) else ROOT
    file = (base / path).resolve()
    return file.relative_to(ROOT), anchor


def location(name, ref):
    """Resolve anchors at read time. Never print file contents."""
    relative, anchor = reference(name, ref)
    file = ROOT / relative
    if not file.is_file():
        raise ValueError(f"{name}: файл не найден — {relative}")
    if not anchor:
        return str(relative)
    with file.open(encoding="utf-8") as stream:
        for number, line in enumerate(stream, 1):
            if anchor in line:
                return f"{relative}:{number}"
    raise ValueError(f"{name}: обнови якорь {ref}")


def owner(path):
    parts = Path(path).parts
    if not parts:
        return None
    if parts[:2] == ("Packages", "Platform") and len(parts) >= 3:
        if path.endswith("/DevSupportImpl/ConfigList.swift"):
            return "Flags"
        if parts[2] in PACKAGES:
            return parts[2]
        return "Build" if parts[-1] == "Package.swift" else None
    if parts[0] in ("PulsePackage", "App"):
        return "Build" if parts[0] == "App" and not path.endswith(".swift") else "PulsePackage"
    if parts[0] == "PulseUITests":
        return "UI"
    if parts[0] in ("Pulse.xcodeproj", "Config", "Makefile"):
        return "Build"
    if path == "Scripts/agent_ui.py":
        return "UI"
    if path == "Scripts/diagnostics.py":
        return "Diagnostics"
    if (parts[0] in ("Scripts", "AGENTS.md", "CLAUDE.md", ".gitignore") or path.startswith("Docs/Agent")
            or path == ".github/workflows/agent-harness.yml"):
        return "Harness"
    if path == "Docs/DesignSystem.md":
        return "DesignSystem"
    if path in ("Docs/MVP.md", "README.md"):
        return "Product"


def changed():
    tracked = output("git", "diff", "--name-only", "-z", "--no-renames", "HEAD", "--")
    untracked = output("git", "ls-files", "-z", "--others", "--exclude-standard")
    return sorted(set((tracked + untracked).split("\0")) - {"", "Docs/AgentState.json"})


def resolve(query):
    key = query.casefold()
    for name, route in ROUTES.items():
        names = [name, *route.get("aliases", [])]
        if name in PACKAGES:
            names.extend(["Platform_" + name, name + "Tests"])
        if key in {entry.casefold() for entry in names}:
            return name, None
    file = (Path.cwd() / query).resolve()
    if not file.is_relative_to(ROOT) or not file.exists():
        file = (ROOT / query).resolve()
    if file.is_relative_to(ROOT):
        name = owner(str(file.relative_to(ROOT)))
        if name and file.exists():
            hit = str(file.relative_to(ROOT)) if file.suffix == ".swift" else None
            return name, hit

    # An exact declaration or target name, not arbitrary source text or comments.
    if re.fullmatch(r"[A-Za-z_]\w*", query):
        pattern = re.compile(r"\b(?:class|struct|actor|protocol|enum|typealias|func)\s+" +
                             re.escape(query) + r"\b")
        hits = {}
        roots = [ROOT / "App", ROOT / "PulseUITests"]
        roots.extend(p / "Sources" for p in PACKAGES.values())
        for folder in roots:
            for path in sorted(folder.rglob("*.swift")):
                if not path.resolve().is_relative_to(ROOT):
                    continue
                relative = path.relative_to(ROOT)
                name = owner(str(relative))
                if folder.name == "Sources" and query == path.relative_to(folder).parts[0]:
                    return folder.parent.name, str((folder / query).relative_to(ROOT))
                for number, line in enumerate(path.read_text().splitlines(), 1):
                    if not line.lstrip().startswith("//") and pattern.search(line):
                        hits.setdefault(name, f"{relative}:{number}")
                        break
        if len(hits) == 1:
            return next(iter(hits.items()))
        if hits:
            raise ValueError("Уточни пакет — " + ", ".join(sorted(hits)))
    raise ValueError("Неизвестная тема. См. Scripts/agent.py list или передай путь к файлу.")


def select(queries, paths=None):
    if paths is None:
        if not queries:
            raise ValueError("Укажи тему, файл или --changed.")
        selected = {}
        for query in queries:
            name, hit = resolve(query)
            if name in selected and selected[name] != hit:
                hit = None  # More than one entry point: show the common route.
            selected[name] = hit
        return selected
    if queries:
        raise ValueError("Выбери либо темы, либо --changed.")
    selected = {}
    ignored = 0
    for path in paths:
        if path == "Docs/AgentRoutes.json":
            # Keep feature changes testable after editing their guidance.
            previous = json.loads(output("git", "show", "HEAD:" + path))
            for name, route in ROUTES.items():
                if previous.get(name) != route:
                    selected[name] = None
            if previous.keys() - ROUTES.keys():
                selected["Harness"] = None
            continue
        name = owner(path)
        if name not in ROUTES:
            ignored += 1
            continue
        selected[name] = None
        if Path(path).name == "Package.swift":
            selected["Build"] = None
    if ignored:
        print(f"Вне карты: {ignored} файл(ов). Проверь git status --short.", file=sys.stderr)
    if not selected:
        raise ValueError("Нет изменений с известными маршрутами.")
    return selected


def context(selected, graph=None):
    if len(selected) > MAX_CONTEXT:
        print("Выбери до двух тем: " + ", ".join(selected))
        return
    for name, hit in selected.items():
        route = ROUTES[name]
        print(f"{name} · {route['title']}\n{route['flow']}")
        if hit:
            print("→", hit)
        else:
            for ref in route["read"]:
                print(" ", location(name, ref))
        if graph is not None and name in graph:
            consumers = sorted(k for k, deps in graph.items() if name in deps)
            print("Зависимости:", ", ".join(sorted(graph[name])) or "нет")
            print("Потребители:", ", ".join(consumers) or "нет")
        if guide(name):
            print("Подробнее:", location(name, guide(name)))
        if tests(name):
            if name in PACKAGES:
                print("Тесты:", (PACKAGES[name] / "Tests").relative_to(ROOT))
            print(f"Scripts/agent.py test {name}")
