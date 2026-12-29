"""Build Pulse once, verify XCTest scenarios by name and index local screenshots."""

from contextlib import contextmanager
import fcntl
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

from agent_context import PROJECT, ROOT, output

SUITE = "PulseUITests/PulseUITests/"
SOURCE = ROOT / "PulseUITests/PulseUITests.swift"
BUILD = ROOT / ".build/agent/ui"


def scenarios(source=SOURCE):
    names = re.findall(r"^    func (test\w+)\(\)", source.read_text(encoding="utf-8"), re.M)
    if not names or len(names) != len(set(names)):
        raise ValueError("Проверь методы PulseUITests")
    return sorted(names)


def select_scenarios(requested, available):
    if requested == ["all"]:
        return available
    if not requested:
        raise ValueError("Укажи сценарии, all или --list")
    unknown = set(requested) - set(available)
    if unknown:
        raise ValueError("Неизвестные сценарии: " + ", ".join(sorted(unknown)))
    return list(dict.fromkeys(requested))


def fingerprint(device, version, root=ROOT):
    digest = sha256()
    digest.update(json.dumps([device, version]).encode())
    for folder in ("App", "Config", "PulsePackage", "Packages/Platform", "PulseUITests", PROJECT.name):
        for top, subdirs, files in os.walk(root / folder):
            subdirs[:] = sorted(d for d in subdirs if not d.startswith(".") and d not in {"Vendor", "xcuserdata"})
            for file in sorted(files):
                if file.startswith(".") or file.endswith(".md"):
                    continue
                path = Path(top) / file
                if path.is_symlink():
                    raise ValueError("Проверь символическую ссылку в исходниках сборки")
                digest.update(str(path.relative_to(root)).encode("utf-8") + b"\0")
                if file == "Local.xcconfig":
                    stat = path.stat()
                    digest.update(str((stat.st_size, stat.st_mtime_ns)).encode())
                else:
                    digest.update(sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def products(derived):
    candidates = list((derived / "Build/Products").glob("Pulse_*.xctestrun"))
    if not candidates:
        raise ValueError("Нет Pulse_*.xctestrun. Проверь build.log или выполни ui без --reuse.")
    return max(candidates, key=lambda p: p.stat().st_mtime_ns)


def stamp(path, signature):
    return {"version": signature, "product": path.name, "digest": sha256(path.read_bytes()).hexdigest()}


def validate(path, signature, state):
    if not state.exists() or json.loads(state.read_text()) != stamp(path, signature):
        raise ValueError("Сборка устарела или отсутствует. Повтори команду без --reuse.")


@contextmanager
def exclusive(directory):
    with (directory / "lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError("Другой запуск ui уже использует эту сборку") from error
        yield


def invoke(args, log):
    with log.open("w") as stream:
        return subprocess.call(args, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)


def prepare(run, device, reuse):
    derived = BUILD / "DerivedData"
    state = BUILD / "build.json"
    version = output("xcodebuild", "-version") + output("xcrun", "--find", "xcodebuild")
    signature = fingerprint(device, version)
    if reuse:
        path = products(derived)
        validate(path, signature, state)
        return path
    state.unlink(missing_ok=True)
    args = ["xcodebuild", "-project", PROJECT.name, "-scheme", "Pulse", "-configuration", "Debug",
            "-derivedDataPath", str(derived), "-destination", device,
            "build-for-testing", "-only-testing:PulseUITests"]
    if invoke(args, run / "build.log"):
        raise ValueError("Ошибка сборки. См. build.log в каталоге запуска.")
    path = products(derived)
    if signature != fingerprint(device, version):
        raise ValueError("Исходники изменились во время сборки. Повтори запуск.")
    state.write_text(json.dumps(stamp(path, signature)))
    return path


def screenshots(folder, names):
    index = {name: [] for name in names}
    manifest = folder / "manifest.json"
    if not manifest.is_file():
        return index
    for entry in json.loads(manifest.read_text()):
        name = entry.get("testIdentifier", "").split("/")[-1].removesuffix("()")
        if name not in index:
            continue
        for item in entry["attachments"]:
            file = item.get("exportedFileName", "")
            if (Path(file).name == file and file.lower().endswith((".png", ".jpg", ".jpeg"))
                    and (folder / file).is_file()):
                index[name].append(str(Path(folder.name) / file))
    return index


def run_ui(names, device, reuse, verify):
    BUILD.mkdir(parents=True, exist_ok=True)
    with exclusive(BUILD):
        run = Path(tempfile.mkdtemp(dir=BUILD, prefix="run-"))
        print(run.relative_to(ROOT), flush=True)
        report = {"scenarios": names, "reused": reuse, "status": "build-failed"}
        summary = run / "summary.json"
        try:
            product = prepare(run, device, reuse)
            result = run / "Tests.xcresult"
            filters = [SUITE + name for name in names]
            args = ["xcodebuild", "test-without-building", "-xctestrun", str(product),
                    "-destination", device, "-parallel-testing-enabled", "NO",
                    "-resultBundlePath", str(result), *["-only-testing:" + name for name in filters]]
            report["status"] = "test-failed"
            code = invoke(args, run / "test.log")
            if not result.is_dir():
                raise ValueError("Нет Tests.xcresult. См. test.log.")
            command = ["xcrun", "xcresulttool"]
            report["screenshots"] = {}
            folder = run / "screenshots"
            if not invoke([*command, "export", "attachments", "--path", str(result),
                           "--output-path", str(folder)], run / "export.log"):
                report["screenshots"] = screenshots(folder, names)
            data = json.loads(output(*command, "get", "test-results", "summary", "--path", str(result)))
            report.update({key: data[key] for key in ("passedTests", "failedTests", "skippedTests")})
            if code or data["failedTests"] or data["skippedTests"]:
                raise ValueError("Сценарии не прошли. См. summary.json и Tests.xcresult.")
            verify(filters, json.loads(output(*command, "get", "test-results", "tests", "--path", str(result))))
            missing = [name for name in names if not report["screenshots"].get(name)]
            if missing:
                report["status"] = "missing-screenshots"
                raise ValueError("Нет скриншотов для " + ", ".join(missing))
            report["status"] = "passed"
            print(f"Прошло {len(names)} · {summary.relative_to(ROOT)}")
        finally:
            summary.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
        return 0
