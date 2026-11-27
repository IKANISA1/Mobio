import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from build_candidate import KEY, URL, main, public_config, candidate_output, payment_origin

REF = "abcdefghijklmnopqrst"
CFG = {URL: f"https://{REF}.supabase.co", KEY:"sb_publishable_"+"a"*28}

class Gate(unittest.TestCase):
    def test_exact_pair_approved_ref(self):
        self.assertEqual(public_config(CFG,REF),CFG)
    def test_wrong_project(self):
        with self.assertRaises(ValueError): public_config(CFG, "b"*20)
    def test_extra_legacy_key(self):
        with self.assertRaises(ValueError): public_config(dict(CFG,SUPABASE_ANON_KEY="legacy"),REF)
    def test_backend_key(self):
        with self.assertRaises(ValueError): public_config(dict(CFG,**{KEY:"sb_secret_"+"a"*28}),REF)
    def test_legacy_jwt(self):
        with self.assertRaises(ValueError): public_config(dict(CFG,**{KEY:"eyJhbGciOiJSUzI1NiJ9.e30.fake"}),REF)
    def test_wrong_origin_or_userinfo(self):
        for origin in (f"http://{REF}.supabase.co", f"https://other@{REF}.supabase.co",
                       f"https://{REF}.supabase.co/path", f"https://{REF}.supabase.co?x=y"):
            with self.subTest(origin=origin),self.assertRaises(ValueError):
                public_config(dict(CFG,**{URL:origin}),REF)
    def test_native_candidate_refuses_a_stale_artifact(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            candidate = candidate_output(root, "apk")
            candidate.parent.mkdir(parents=True)
            candidate.write_bytes(b"prior candidate")
            with self.assertRaisesRegex(ValueError, "fresh checkout"):
                candidate_output(root, "apk")

    def test_web_candidate_refuses_an_existing_tree_even_without_index(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "build/web").mkdir(parents=True)
            with self.assertRaisesRegex(ValueError, "fresh checkout"):
                candidate_output(root, "web")

    def test_validation_never_invokes_flutter(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"public.json"; f.write_text(json.dumps(CFG))
            with patch("build_candidate.subprocess.run") as invocation:
                main(["web","--project-ref",REF,"--config",str(f),"--validate-only"])
                invocation.assert_not_called()
    def test_local_only_checks_without_any_backend_fields(self):
        with patch("build_candidate.subprocess.run") as invocation:
            main(["web", "--local-tools-only", "--validate-only"])
            invocation.assert_not_called()

    def test_local_only_refuses_even_one_backend_field(self):
        for args in (["--project-ref", REF], ["--config", "never-open.json"]):
            with self.subTest(args=args), self.assertRaises(SystemExit):
                main(["web", "--local-tools-only", "--validate-only", *args])

    def test_online_mode_refuses_a_missing_backend_field(self):
        with self.assertRaises(SystemExit):
            main(["web", "--project-ref", REF, "--validate-only"])

    def test_payment_link_origin_is_separate_from_ride_board_config(self):
        self.assertEqual(payment_origin("https://payments.example/"),"https://payments.example")
        for unsafe in ("http://payments.example","https://user@payments.example","https://payments.example/pay",
                       "https://payments.example:8443","https://payments.example?recipient=person"):
            with self.subTest(unsafe=unsafe), self.assertRaises(ValueError):
                payment_origin(unsafe)
        with patch("build_candidate.subprocess.run") as invocation:
            main(["web","--local-tools-only","--payment-request-origin","https://payments.example","--validate-only"])
            invocation.assert_not_called()

    def test_android_signing_remains_required(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"public.json"; f.write_text(json.dumps(CFG))
            with patch("build_candidate.subprocess.run") as invocation, self.assertRaises(SystemExit):
                main(["appbundle","--project-ref",REF,"--config",str(f)])
                invocation.assert_not_called()

if __name__=="__main__":
    unittest.main(verbosity=2)
