import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from app.redirects import safe_redirect_target  # noqa: E402


class SafeRedirectTargetTest(unittest.TestCase):
    def test_keeps_local_paths(self):
        for rd in ["/", "/matrix", "/admin/?tab=users", "/wiki/Page#top"]:
            self.assertEqual(safe_redirect_target(rd), rd)

    def test_rejects_other_sites(self):
        for rd in [
            "https://evil.example/login",
            "http://evil.example",
            "//evil.example",
            "/\\evil.example",
            "\\\\evil.example",
            "javascript:alert(1)",
            "evil.example",
        ]:
            self.assertEqual(safe_redirect_target(rd), "/", rd)

    def test_rejects_control_characters(self):
        for rd in ["/\r\nLocation: https://evil.example", "/\t/x", "/\x00"]:
            self.assertEqual(safe_redirect_target(rd), "/", repr(rd))

    def test_rejects_empty_and_uses_default(self):
        self.assertEqual(safe_redirect_target(""), "/")
        self.assertEqual(safe_redirect_target(None), "/")
        self.assertEqual(safe_redirect_target("https://evil.example", default="/home"), "/home")


if __name__ == "__main__":
    unittest.main()
