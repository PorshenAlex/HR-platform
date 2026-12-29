"""Offline regression tests. No simulator, network or project mutation."""

import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import agent
import agent_ui as ui
import agent_context as routes
import agent_checks as checks
import agent_review as review


def rendered(*topics):
    stream = io.StringIO()
    with contextlib.redirect_stdout(stream):
        routes.context(routes.select(topics))
    return stream.getvalue()


class UIScenarioTests(unittest.TestCase):
    def test_discovery_filters_and_screenshots(self):
        names = ui.scenarios()
        self.assertEqual(ui.select_scenarios(["all"], names), names)
        self.assertEqual(ui.select_scenarios([names[0]] * 2, names), names[:1])
        for invalid in [[], ["testUnknown"], ["all", names[0]]]:
            self.assertRaises(ValueError, ui.select_scenarios, invalid, names)
        source = ui.SOURCE.read_text()
        for name in names:
            method = source.split("    func " + name + "()", 1)[1].split("\n    }", 1)[0]
            self.assertIn("attachScreenshot(", method, name)

    def test_stale_build_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            app = root / "App"
            app.mkdir()
            product = root / "Pulse_test.xctestrun"
            state = root / "build.json"
            product.write_bytes(b"build")
            one = ui.fingerprint("phone", "xcode", root)
            state.write_text(json.dumps(ui.stamp(product, one)))
            ui.validate(product, one, state)
            self.assertNotEqual(one, ui.fingerprint("pad", "xcode", root))
            self.assertNotEqual(one, ui.fingerprint("phone", "different", root))
            (app / "screen.swift").write_text("struct Screen {}")
            two = ui.fingerprint("phone", "xcode", root)
            self.assertRaises(ValueError, ui.validate, product, two, state)
            product.write_bytes(b"changed")
            self.assertRaises(ValueError, ui.validate, product, one, state)

    def test_ui_reports_only_selected_local_images(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory) / "shots"
            folder.mkdir()
            (folder / "ok.png").write_bytes(b"mock")
            attachments = [{"exportedFileName": item} for item in ("ok.png", "out.log", "no.png", "../x.png")]
            (folder / "manifest.json").write_text(json.dumps([
                {"testIdentifier": "PulseUITests/testA()", "attachments": attachments},
                {"testIdentifier": "PulseUITests/testB()", "attachments": attachments}
            ]))
            self.assertEqual(ui.screenshots(folder, ["testA"]), {"testA": ["shots/ok.png"]})

    def test_testkit_is_for_tests_only(self):
        self.assertRaises(ValueError, checks.check_direction, "PulsePackage", "PulseImpl",
                          "NetworkKit", "NetworkKitTestKit")


class NavigationTests(unittest.TestCase):
    def test_every_route_is_short_and_references_real_files(self):
        for name in routes.ROUTES:
            with self.subTest(name=name):
                text = rendered(name)
                self.assertLessEqual(len(text), 1200)
                self.assertNotIn(str(routes.ROOT), text)
                self.assertNotIn(".build/", text)
                self.assertNotIn("Local.xcconfig", text)

    def test_selective_context(self):
        text = rendered("ff")
        self.assertIn("ConfigList.swift:", text)
        self.assertIn("RemoteConfigImpl/RemoteConfig.swift:", text)
        self.assertNotIn("NetworkKit", text)
        self.assertNotIn("ConfigList", rendered("RemoteConfig"))
        self.assertNotIn(".swift", rendered("login", "flags", "zip"))

    def test_path_target_symbol_and_alias(self):
        for query in ("Packages/Platform/NetworkKit/Package.swift", "NetworkKitImpl",
                      "BearerTokenAdapter", "HTTP", "сеть"):
            self.assertEqual(routes.resolve(query)[0], "NetworkKit")
        self.assertIn("People.swift:", rendered("PulseAvatarView"))
        self.assertNotIn("ChartView.swift", rendered("PulseAvatarView"))
        self.assertIn("ObservationImpl", rendered("zip"))
        self.assertRaises(ValueError, routes.resolve, "WrongPackage")
        self.assertRaises(ValueError, routes.location, "Files", "Sources/FilesAPI/ImageLoading.swift#MissingType")

    def test_changes_include_staged_and_new_files_and_exclude_unrelated_material(self):
        with patch.object(routes, "output", side_effect=[
            "Packages/Platform/StorageKit/Tests/removed.swift\0",
            "Docs/notes.md\0Packages/Platform/Files/Sources/new.swift\0"
        ]):
            warnings = io.StringIO()
            with contextlib.redirect_stderr(warnings):
                selected = routes.select([], routes.changed())
            self.assertEqual(set(selected), {"Files", "StorageKit"})
            self.assertNotIn("notes.md", warnings.getvalue())
        self.assertRaises(ValueError, routes.select, [], [])

    def test_graph_only_discloses_direct_neighbors(self):
        graph = {"NetworkKit": {"FoundationKit"}, "FoundationKit": set(),
                 "Service": {"NetworkKit"}, "Unrelated": {"Service"}}
        stream = io.StringIO()
        with contextlib.redirect_stdout(stream):
            routes.context(routes.select(["NetworkKit"]), graph)
        self.assertIn("Зависимости: FoundationKit", stream.getvalue())
        self.assertIn("Потребители: Service", stream.getvalue())
        self.assertNotIn("Unrelated", stream.getvalue())

    def test_guidance_changes_keep_feature_tests_selectable(self):
        old = dict(routes.ROUTES, Files={"flow": "old"})
        paths = ["Packages/Platform/Files/Sources/FilesAPI/ImageLoading.swift", "Docs/AgentRoutes.json"]
        with patch.object(routes, "output", return_value=json.dumps(old)):
            self.assertEqual(agent.test_plan(routes.select([], paths)), ["FilesTests"])


class ReviewTests(unittest.TestCase):
    def setUp(self):
        stack = contextlib.ExitStack()
        self.addCleanup(stack.close)
        self.root = Path(stack.enter_context(tempfile.TemporaryDirectory())).resolve()
        self.state = self.root / "state.json"
        package = self.root / "Packages/Platform/DevSupport"
        self.source = package / "Sources/DevSupportImpl/ConfigList.swift"
        self.source.parent.mkdir(parents=True)
        self.source.write_text("enum ConfigInput { static let count = 1 }")
        self.guide = package / "README.md"
        self.guide.write_text("## Editor\nOne option.\n## Other\nOther details.")
        self.cards = {
            "DevSupport": {"flow": "Editor", "read": ["Sources/DevSupportImpl/ConfigList.swift"]},
            "Flags": {"flow": "Edit flags", "read": [str(self.source.relative_to(self.root))],
                      "guide": "Packages/Platform/DevSupport/README.md#Editor"},
        }
        for module in (routes, review):
            stack.enter_context(patch.multiple(module, ROOT=self.root, PACKAGES={"DevSupport": package},
                                               ROUTES=self.cards))
        stack.enter_context(patch.object(review, "STATE", self.state))
        stack.enter_context(contextlib.redirect_stdout(io.StringIO()))
        review.review(["DevSupport", "Flags"])

    def test_same_path_and_symbol_but_changed_behavior(self):
        self.source.write_text("enum ConfigInput { static let count = 2 }")
        before = self.state.read_bytes()
        with self.assertRaises(ValueError) as error:
            review.review()
        for topic in self.cards:
            self.assertIn(topic, str(error.exception))
        self.assertEqual(before, self.state.read_bytes())
        self.cards["Flags"]["flow"] = "Edit two flags"
        review.review(["Flags"])
        self.assertRaisesRegex(ValueError, "DevSupport", review.review)
        self.guide.write_text("## Editor\nOne option.\n## Other\nUpdated details.")
        review.review(["DevSupport"])
        review.review()

    def test_new_untracked_file_rename_and_removal(self):
        original = self.state.read_bytes()
        extra = self.source.with_name("Extra.swift")
        extra.write_text("struct Extra {}")
        self.assertRaisesRegex(ValueError, "DevSupport", review.review)
        self.assertRaisesRegex(ValueError, "unchanged", review.review, ["DevSupport"])
        review.review(["DevSupport"], "Extracted a helper without changing the editor")
        self.assertIn("unchanged", json.loads(self.state.read_text())["DevSupport"])
        extra = extra.rename(extra.with_name("Renamed.swift"))
        self.assertRaisesRegex(ValueError, "DevSupport", review.review)
        extra.unlink()
        self.assertRaisesRegex(ValueError, "DevSupport", review.review)
        self.state.write_bytes(original)
        review.review()

    def test_no_blanket_confirmation_or_partial_writes(self):
        self.source.write_text("struct Replacement {}")
        before = self.state.read_bytes()
        self.cards["Flags"]["flow"] = "New flags"
        self.assertRaises(ValueError, review.review, ["Flags", "DevSupport"])
        self.assertRaises(ValueError, review.review, ["Flags", "DevSupport"], "Refactor")
        self.assertRaises(ValueError, review.review, ["DevSupport"], " ")
        self.assertRaises(ValueError, review.review, ["Missing"])
        self.assertEqual(before, self.state.read_bytes())

    def test_unmapped_source_and_ignored_build_products(self):
        build = self.root / ".build"
        build.mkdir()
        (build / "Generated.swift").write_text("ignored")
        review.review()
        (self.root / "NewFeature.swift").write_text("struct NewFeature {}")
        self.assertRaisesRegex(ValueError, "NewFeature.swift", review.review)

    def test_context_only_reads_selected_inputs(self):
        # An unrelated, undecodable file would fail a repository-wide read.
        (self.root / "Foreign.swift").write_bytes(b"\xff")
        self.assertFalse(review.stale_topics({"Flags"}))
        self.source.write_text("enum ConfigInput { static let count = 2 }")
        self.assertEqual(set(review.stale_topics({"Flags"})), {"Flags"})

    def test_new_and_retired_scenario(self):
        self.cards["Preview"] = dict(self.cards["Flags"])
        self.assertRaisesRegex(ValueError, "Preview", review.review)
        review.review(["Preview"])
        del self.cards["Preview"]
        self.assertRaisesRegex(ValueError, "Preview", review.review)
        review.review(["Preview"])
        review.review()


class TestSelectionTests(unittest.TestCase):
    def test_transitive_impact_and_scope(self):
        graph = {"StorageKit": set(), "RemoteConfig": {"StorageKit"},
                 "DevSupport": {"RemoteConfig"}, "PulsePackage": {"DevSupport"},
                 "NetworkKit": set()}
        self.assertEqual(agent.test_plan(["StorageKit"]), ["StorageKitTests"])
        self.assertEqual(agent.test_plan(["StorageKit"], graph), [
            "DevSupportTests", "PulsePackageTests", "PulseUITests", "RemoteConfigTests", "StorageKitTests"
        ])
        self.assertEqual(agent.test_plan(["Flags", "UI"]),
                         ["DevSupportTests", "PulseUITests", "RemoteConfigTests"])
        self.assertRaises(ValueError, agent.test_plan, ["Build"])

    def test_device_specific_runtimes(self):
        devices = {
            "SimRuntime.iOS-27-2-iPhone19-4": [{"name": "iPhone 17", "state": "Booted", "udid": "a"}],
            "SimRuntime.iOS-27-3": [{"name": "iPhone 18", "state": "Shutdown", "udid": "b"}],
            "SimRuntime.iOS-27-4": [{"name": "iPad", "state": "Booted", "udid": "c"}],
        }
        self.assertEqual(agent.destination(devices), "platform=iOS Simulator,id=b")
        self.assertRaises(ValueError, agent.destination, {})

    def test_xcode_cannot_silently_drop_a_suite_or_selected_method(self):
        report = {"testNodes": [{"children": [{"name": "PulseUITests", "result": "Passed", "children": [
            {"name": "PulseUITests", "children": [{"name": "testLogin()", "result": "Passed"}]}
        ]}]}]}
        agent.verify_results(["PulseUITests/PulseUITests/testLogin"], report)
        self.assertRaises(ValueError, agent.verify_results, ["FilesTests"], report)
        self.assertRaises(ValueError, agent.verify_results, ["PulseUITests/PulseUITests/testOther"], report)


class ArchitectureTests(unittest.TestCase):
    def test_cycles_and_direction(self):
        self.assertRaisesRegex(ValueError, "Цикл", checks.acyclic, {"A": {"B"}, "B": {"A"}})
        for edge in [
            ("Files", "FilesAPI", "Files", "FilesImpl"),
            ("Files", "FilesImpl", "PulsePackage", "PulseAPI"),
            ("Diagnostics", "DiagnosticsImpl", "MetricsKit", "MetricsKitImpl"),
        ]:
            self.assertRaises(ValueError, checks.check_direction, *edge)
        checks.check_direction("Authorization", "AuthorizationUI", "DesignSystem", "DesignSystemImpl")
        checks.check_direction("PulsePackage", "PulseImpl", "MetricsKit", "MetricsKitImpl")

    def test_missing_project_reference(self):
        with patch.object(checks, "project_packages", return_value=set()):
            self.assertRaisesRegex(ValueError, "навигатор", checks.check_scheme)


if __name__ == "__main__":
    unittest.main()
