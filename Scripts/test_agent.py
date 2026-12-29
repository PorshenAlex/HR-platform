"""Offline regression tests. No simulator, network or project mutation."""

import contextlib
import io
import unittest
from unittest.mock import patch

import agent
import agent_context as routes
import agent_checks as checks


def rendered(*topics):
    stream = io.StringIO()
    with contextlib.redirect_stdout(stream):
        routes.context(routes.select(topics))
    return stream.getvalue()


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
