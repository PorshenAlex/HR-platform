#!/usr/bin/env python3
"""Local, on-demand navigation and focused Xcode tests. Python 3.9+, stdlib only."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from agent_checks import check, check_routes, dependencies
from agent_context import MAX_CONTEXT, PROJECT, ROOT, ROUTES, changed, context, output, select, tests
from agent_review import review, stale_topics


def test_plan(selected, graph=None):
    filters = set()
    for name in selected:
        if not tests(name):
            raise ValueError(f"{name}: см. Scripts/agent.py context {name} для выбора проверки.")
        filters.update(tests(name))
    if graph is not None:
        touched = {name for name in graph if filters.intersection(tests(name))}
        while True:
            dependents = {name for name, deps in graph.items() if deps & touched}
            if dependents <= touched:
                break
            touched.update(dependents)
        if "PulsePackage" in touched:
            filters.add("PulseUITests")
        for name in touched:
            filters.update(tests(name))
    return sorted(f for f in filters if "/" not in f or f.split("/")[0] not in filters)


def destination(devices):
    phones = []
    for runtime, entries in devices.items():
        version = re.search(r"\.iOS-(\d+(?:-\d+)*)", runtime)
        if not version:
            continue
        numbers = tuple(map(int, version[1].split("-")))
        for device in entries:
            if numbers[0] >= 17 and device["name"].startswith("iPhone"):
                phones.append((numbers, device["state"] == "Booted", device["udid"]))
    if not phones:
        raise ValueError("Нет доступного iPhone с iOS 17+. Укажи --destination.")
    return "platform=iOS Simulator,id=" + max(phones)[2]


def verify_results(filters, report):
    passed = set()
    for root in report["testNodes"]:
        for bundle in root.get("children", []):
            if bundle.get("result") != "Passed":
                continue
            passed.add(bundle["name"])
            for suite in bundle.get("children", []):
                for case in suite.get("children", []):
                    if case.get("result") == "Passed":
                        passed.add("/".join([bundle["name"], suite["name"], case["name"].removesuffix("()")]))
    missing = set(filters) - passed
    if missing:
        raise ValueError("Нет успешного результата для " + ", ".join(sorted(missing)))


def run_tests(filters, device):
    build = ROOT / ".build/agent"
    build.mkdir(parents=True, exist_ok=True)
    run = Path(tempfile.mkdtemp(dir=build, prefix="run-"))
    log, result = run / "build.log", run / "Tests.xcresult"
    args = ["xcodebuild", "-project", PROJECT.name, "-scheme", "Pulse",
            "-derivedDataPath", str(build / "DerivedData"), "-destination", device,
            "-parallel-testing-enabled", "NO", "-resultBundlePath", str(result),
            "test", *["-only-testing:" + name for name in filters]]
    print(f"{device} · {log.relative_to(ROOT)}", flush=True)
    with log.open("w") as stream:
        code = subprocess.call(args, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)
    if code:
        with log.open(errors="replace") as stream:
            errors = []
            for line in stream:
                if "error:" in line or "failed (" in line:
                    errors.append(line.rstrip()[:300])
                    if len(errors) == 6:
                        break
        print("\n".join(errors) or "Подробности в build.log", file=sys.stderr)
        return code
    report = json.loads(output("xcrun", "xcresulttool", "get", "test-results", "tests", "--path", str(result)))
    verify_results(filters, report)
    summary = json.loads(output("xcrun", "xcresulttool", "get", "test-results", "summary", "--path", str(result)))
    print(f"Passed: {summary['passedTests']} · Failed: {summary['failedTests']} · Skipped: {summary['skippedTests']}")
    return 0 if summary["passedTests"] and not summary["failedTests"] else 1


def simulator(device):
    if device or os.getenv("PHONE"):
        return device or os.getenv("PHONE")
    devices = json.loads(output("xcrun", "simctl", "list", "devices", "available", "-j"))
    return destination(devices["devices"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("list", help="Темы и пакеты")
    audit = commands.add_parser("check", help="Проверка карты, архитектуры и схемы")
    audit.add_argument("--portable", action="store_true", help="Без SwiftPM и plutil")
    record = commands.add_parser("review", help="Найти устаревшие темы или зафиксировать сверку указанных тем")
    record.add_argument("topics", nargs="*", metavar="TOPIC")
    record.add_argument("--unchanged", metavar="REASON", help="Почему описание одной темы остаётся верным")
    scope = argparse.ArgumentParser(add_help=False)
    scope.add_argument("topics", nargs="*", metavar="TOPIC")
    scope.add_argument("--changed", action="store_true", help="Изменения относительно HEAD и новые файлы")
    lookup = commands.add_parser("context", parents=[scope], help="Показать одну или две темы")
    lookup.add_argument("--deps", action="store_true", help="Прямые зависимости и потребители пакета (SwiftPM)")
    test = commands.add_parser("test", parents=[scope], help="Запустить тесты выбранных тем")
    test.add_argument("--affected", action="store_true", help="Включить потребителей по графу SwiftPM")
    test.add_argument("--dry-run", action="store_true", help="Показать выбор тестов без запуска")
    test.add_argument("--destination", help="Симулятор в формате xcodebuild")
    ui = commands.add_parser("ui", help="UI-сценарии и скриншоты")
    ui.add_argument("names", nargs="*", metavar="SCENARIO")
    ui.add_argument("--list", action="store_true", help="Показать сценарии без Xcode")
    ui.add_argument("--destination", help="Симулятор в формате xcodebuild")
    ui.add_argument("--reuse", action="store_true", help="Проверить и повторно использовать сборку ui")
    args = parser.parse_args()
    if args.command == "ui":
        from agent_ui import run_ui, scenarios, select_scenarios
        available = scenarios()
        if args.list:
            print(*available, sep="\n")
            return 0
        names = select_scenarios(args.names, available)
        return run_ui(names, simulator(args.destination), args.reuse, verify_results)
    if args.command == "list":
        for name, route in ROUTES.items():
            print(f"{name:14} {route['title']}")
    elif args.command == "check":
        check(portable=args.portable)
    elif args.command == "review":
        check_routes(portable=True)
        review(args.topics, args.unchanged)
        if not args.topics:
            print("OK · Все темы сверены")
    else:
        selected = select(args.topics, changed() if args.changed else None)
        if args.command == "context":
            if len(selected) <= MAX_CONTEXT:
                stale = stale_topics(selected)
                if stale:
                    print("Сначала сверь с кодом: " + ", ".join(stale) + ". См. Scripts/agent.py review.",
                          file=sys.stderr)
            context(selected, dependencies() if args.deps else None)
            return
        filters = test_plan(selected, dependencies() if args.affected else None)
        print("Pulse · " + ", ".join(filters), flush=True)
        if not args.dry_run:
            return run_tests(filters, simulator(args.destination))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"agent: {error}")
