"""Structural checks for Pulse. Read evaluated SwiftPM manifests, not Swift syntax."""

from concurrent.futures import ThreadPoolExecutor
from graphlib import CycleError, TopologicalSorter
import json
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

from agent_context import PACKAGES, PROJECT, ROOT, ROUTES, SCHEME, guide, location, output, tests


def require(condition, message):
    if not condition:
        raise ValueError(message)


def acyclic(graph):
    try:
        TopologicalSorter(graph).prepare()
    except CycleError as error:
        raise ValueError("Цикл: " + " → ".join(error.args[1])) from error


def load_manifest(path):
    command = ["swift", "package", "--package-path", str(path), "dump-package"]
    result = subprocess.run(command, text=True, capture_output=True, cwd=ROOT)
    if result.returncode:
        raise ValueError(f"{path.name}/Package.swift: {result.stderr[-600:]}")
    return json.loads(result.stdout)


def check_direction(package, target, other, dependency):
    edge = f"{target} → {dependency}"
    require(not dependency.endswith("TestKit") or target.endswith("TestKit"),
            f"Тестовый продукт в рабочем таргете: {edge}")
    if package != "PulsePackage":
        require(other != "PulsePackage", f"Platform зависит от приложения: {edge}")
    if target.endswith("API"):
        require(dependency.endswith("API"), f"API зависит от реализации: {edge}")
    if package != other and package != "PulsePackage":
        ui = target in ("AuthorizationUI", "DevSupportImpl") and dependency == "DesignSystemImpl"
        require(ui or dependency.endswith("API"), f"Обход API другого сервиса: {edge}")


def dependencies():
    with ThreadPoolExecutor(max_workers=4) as pool:
        manifests = dict(zip(PACKAGES, pool.map(load_manifest, PACKAGES.values())))
    graph = {name: set() for name in PACKAGES}
    target_graph = {}
    owners = {path.resolve(): name for name, path in PACKAGES.items()}
    for name, manifest in manifests.items():
        for dep in manifest["dependencies"]:
            require("fileSystem" in dep, f"{name}: зависимость вне локального графа")
            path = Path(dep["fileSystem"][0]["path"]).resolve()
            require(path in owners, f"{name}: неизвестный локальный пакет {path.name}")
            other = owners[path]
            require(name == "PulsePackage" or other != "PulsePackage", f"{name} → PulsePackage")
            graph[name].add(other)
        for target in manifest["targets"]:
            key = target["name"]
            require(key not in target_graph, f"Повтор имени таргета {key}")
            target_graph[key] = set()
        suites = {t["name"] for t in manifest["targets"] if t["type"] == "test"}
        require(suites == set(tests(name)), f"{name}: проверь тестовые таргеты {sorted(suites)}")
    acyclic(graph)

    for name, manifest in manifests.items():
        products = {}
        for other in graph[name]:
            for product in manifests[other]["products"]:
                products[(other.lower(), product["name"])] = (other, product["targets"])
        local = {target["name"] for target in manifest["targets"]}
        for target in manifest["targets"]:
            key = target["name"]
            for dep in target["dependencies"]:
                if "product" in dep:
                    product, package = dep["product"][:2]
                    lookup = ((package or "").lower(), product)
                    require(lookup in products, f"{key}: неизвестный продукт {package}.{product}")
                    other, edges = products[lookup]
                else:
                    item = dep.get("target") or dep.get("byName")
                    require(item and item[0] in local, f"{key}: укажи внешний продукт через .product")
                    other, edges = name, [item[0]]
                for edge in edges:
                    require(edge in target_graph, f"{key}: нет таргета {edge}")
                    if target["type"] != "test":
                        check_direction(name, key, other, edge)
                    target_graph[key].add(edge)
    acyclic(target_graph)
    return graph


def project_packages():
    project = json.loads(output("plutil", "-convert", "json", "-o", "-", str(PROJECT / "project.pbxproj")))
    objects = project["objects"]
    root = objects[project["rootObject"]]
    app = next(objects[key] for key in root["targets"] if objects[key]["name"] == "Pulse")
    products = [objects[k] for k in app["packageProductDependencies"]]
    require([p["productName"] for p in products] == ["PulsePackage"], "Pulse должен подключать PulsePackage")
    ref = products[0].get("package")
    require(ref in root.get("packageReferences", []) and objects[ref].get("relativePath") == "PulsePackage",
            "Потеряна явная ссылка на локальный PulsePackage")

    def folders(key, parent):
        obj = objects[key]
        path = parent / obj.get("path", "")
        if obj["isa"] == "PBXGroup":
            for child in obj["children"]:
                yield from folders(child, path)
        elif obj.get("lastKnownFileType") == "folder":
            yield path.resolve()

    return set(folders(root["mainGroup"], ROOT))


def check_scheme(*, portable=False):
    expected = {suite: path for name, path in PACKAGES.items() for suite in tests(name)}
    expected["PulseUITests"] = PROJECT
    registered = {}
    for test in ET.parse(SCHEME).findall(".//TestableReference"):
        ref = test.find("BuildableReference")
        name = ref.get("BlueprintName")
        require(test.get("skipped") != "YES", f"{name} отключён в схеме Pulse")
        require(name not in registered, f"Дубль {name} в схеме Pulse")
        registered[name] = ROOT / ref.get("ReferencedContainer").removeprefix("container:")
    for name in sorted(registered.keys() | expected.keys()):
        require(registered.get(name) == expected.get(name), f"Проверь {name} в схеме Pulse")
    if not portable:
        included = project_packages()
        for name, path in PACKAGES.items():
            require(path in included, f"Добавь {name} в навигатор Pulse.xcodeproj")
    return registered


def check_routes(*, portable=False):
    require((ROOT / "AGENTS.md").stat().st_size <= 2400, "Вынеси детали из AGENTS.md в тематические маршруты")
    missing = set(PACKAGES) - ROUTES.keys()
    require(not missing, f"Нет маршрута для {sorted(missing)}")
    registered = check_scheme(portable=portable)
    aliases = set()
    for name, route in ROUTES.items():
        for alias in [name, *route.get("aliases", [])]:
            require(alias.casefold() not in aliases, f"Неоднозначное имя {alias}")
            aliases.add(alias.casefold())
        require(route["read"] and route["flow"] and route["title"], f"Пустой маршрут {name}")
        for ref in route["read"]:
            location(name, ref)
        if guide(name):
            location(name, guide(name))
        for item in tests(name):
            suite, *parts = item.split("/")
            require(suite in registered, f"{name}: неизвестный тест {item}")
            if parts:
                require(suite == "PulseUITests" and len(parts) == 2 and parts[0] == "PulseUITests",
                        f"Проверь фильтр {item}")
                location(name, f"PulseUITests/PulseUITests.swift#func {parts[1]}(")
    return registered


def check(*, portable=False):
    from agent_review import review
    registered = check_routes(portable=portable)
    review()
    if not portable:
        dependencies()
    print(f"OK · {len(ROUTES)} тем · {len(PACKAGES)} пакетов · {len(registered)} тестовых таргетов")
