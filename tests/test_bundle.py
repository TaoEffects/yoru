import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("check_bundle", Path(__file__).resolve().parents[1] / "tools/check-bundle.py")
bundle = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bundle)


class BundleTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.app = Path(self.temp.name) / "Yoru Public.app"
        self.frameworks = self.app / "Contents/Frameworks"
        self.frameworks.mkdir(parents=True)
        (self.app / "Contents/MacOS").mkdir()
        (self.app / "Contents/MacOS/Yoru").touch()
        for name in ("libmpv.2.dylib", "libcodec.dylib"):
            (self.frameworks / name).touch()
        self.thin = False
        self.path = "@executable_path/../Frameworks"
        self.deps = {"Yoru": ["@rpath/libmpv.2.dylib"],
                     "libmpv.2.dylib": ["@loader_path/libcodec.dylib"],
                     "libcodec.dylib": ["/usr/lib/libSystem.B.dylib"]}
        self.mock = patch.object(bundle, "command", self.inspect)
        self.mock.start()
        self.addCleanup(self.mock.stop)

    def inspect(self, *args):
        name = Path(args[-1]).name
        if args[0] == "lipo":
            return "arm64" if self.thin and name == "libcodec.dylib" else "x86_64 arm64"
        if "-l" in args:
            return f"cmd LC_RPATH\n cmdsize 48\n path {self.path} (offset 12)\n" if name == "Yoru" else ""
        return "header:\n" + "".join(f"\t{d} (compatibility version 1.0.0, current version 1.0.0)\n" for d in self.deps[name])

    def test_self_contained_bundle_with_spaces(self):
        self.assertEqual(bundle.check_bundle(self.app), 3)

    def test_missing_engine(self):
        (self.frameworks / "libmpv.2.dylib").unlink()
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)

    def test_missing_transitive_codec(self):
        (self.frameworks / "libcodec.dylib").unlink()
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)

    def test_external_iina_rpath(self):
        self.path = "/Applications/IINA.app/Contents/Frameworks"
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)

    def test_absolute_homebrew_dependency(self):
        self.deps["libcodec.dylib"] = ["/opt/homebrew/lib/libcodec.dylib"]
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)

    def test_missing_intel_slice_in_codec(self):
        self.thin = True
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)

    def test_external_path_cannot_hide_behind_system_prefix(self):
        self.deps["libcodec.dylib"] = ["/usr/lib/../../Applications/IINA.app/libmpv.dylib"]
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)

    def test_symlink_cannot_escape_bundle(self):
        outside = Path(self.temp.name) / "external.dylib"
        outside.touch()
        engine = self.frameworks / "libmpv.2.dylib"
        engine.unlink()
        engine.symlink_to(outside)
        with self.assertRaises(bundle.BundleError):
            bundle.check_bundle(self.app)


if __name__ == "__main__":
    unittest.main()
