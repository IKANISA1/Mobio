#!/usr/bin/env python3
"""Build, but never publish, a local-tools or isolated ride-board candidate."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

URL = "MOBIO_UTILITY_SUPABASE_URL"
KEY = "MOBIO_UTILITY_SUPABASE_PUBLISHABLE_KEY"
PUBLIC_NAMES = {URL, KEY}
PAYMENT = "MOBIO_PAYMENT_REQUEST_ORIGIN"
APP_OUTPUTS = {"apk":"build/app/outputs/flutter-apk/app-release.apk",
               "appbundle":"build/app/outputs/bundle/release/app-release.aab",
               "web":"build/web/index.html"}

def public_config(blob, expected_ref):
    if not re.fullmatch(r"[a-z0-9]{20}", expected_ref):
        raise ValueError("An exact, reviewed Supabase project reference is required.")
    if not isinstance(blob, dict) or set(blob) != PUBLIC_NAMES:
        raise ValueError("Provide exactly the two Mobio Utility public build fields.")
    if blob[URL] != f"https://{expected_ref}.supabase.co":
        raise ValueError("URL does not match the declared Mobio Utility project.")
    if not isinstance(blob[KEY], str) or not re.fullmatch(r"sb_publishable_[A-Za-z0-9_-]{16,180}", blob[KEY]):
        raise ValueError("A project publishable key is required; backend keys and JWTs are rejected.")
    return {key: blob[key] for key in sorted(PUBLIC_NAMES)}

def payment_origin(value):
    if not re.fullmatch(r"https://[a-z0-9-]+(?:\.[a-z0-9-]+)+/?", value):
        raise ValueError("BioPay needs the exact verified HTTPS origin without a path, query or fragment.")
    return value.rstrip("/")

def sha256_file(path):
    with Path(path).open("rb") as reader:
        return hashlib.file_digest(reader, "sha256").hexdigest()

def candidate_output(root, target):
    output = root / APP_OUTPUTS[target]
    # Web has multiple independently cacheable files; refuse any prior web tree.
    # For native builds also guard Flutter's intermediate output for this variant.
    paths = (output.parent,) if target == "web" else (
        output, root / ("build/app/outputs/apk/release/app-release.apk" if target == "apk"
                        else "build/app/intermediates/bundle_manifest/release"),
    )
    if any(os.path.lexists(path) for path in paths):
        raise ValueError("Candidate output already exists. Build in a fresh checkout.")
    return output


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("target", choices=tuple(APP_OUTPUTS))
    p.add_argument("--local-tools-only", action="store_true", help="Compile without ride-board configuration")
    p.add_argument("--project-ref", help="Reference of the approved dedicated utility project")
    p.add_argument("--config", type=Path, help="JSON containing only the two documented public Dart fields")
    p.add_argument("--payment-request-origin", help="Verified HTTPS Mobio recipient-page origin (optional)")
    p.add_argument("--flutter", default=os.environ.get("FLUTTER_BIN", "flutter"))
    p.add_argument("--receipt", type=Path, help="New JSON receipt with no values or credentials")
    p.add_argument("--validate-only", action="store_true", help="Offline shape validation; never claims hosted auth")
    a=p.parse_args(argv)
    if a.local_tools_only:
        if a.project_ref is not None or a.config is not None:
            p.error("Local tools must not include a ride-board project or config.")
        config = {}
    else:
        if a.project_ref is None or a.config is None:
            p.error("Select --local-tools-only or provide both --project-ref and --config.")
        config = public_config(json.loads(a.config.read_text()), a.project_ref)
    mode = "local_tools_only" if a.local_tools_only else "isolated_ride_board"
    if a.payment_request_origin is not None:
        config[PAYMENT] = payment_origin(a.payment_request_origin)
    if a.validate_only:
        print(f"Utility {mode} configuration valid. No cloud or device check performed.")
        return
    root=Path(__file__).resolve().parents[2]
    # Preserve the original Android release signing requirement.
    if a.target!="web" and not (root/"android/key.properties").is_file():
        p.error("Android release build requires the separately authorised signing configuration.")
    receipt=a.receipt.resolve() if a.receipt else None
    if receipt is not None and receipt.exists():
        p.error("Receipt path already exists; use a new path.")
    rev=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip()
    tracked=subprocess.check_output(["git","status","--porcelain","--untracked-files=all"],cwd=root,text=True)
    if tracked:
        p.error("Candidate must be built from a clean checkout with no untracked source files.")
    output=candidate_output(root,a.target)
    with tempfile.TemporaryDirectory(prefix="mobio-utility-public-defines-") as working:
        f=Path(working)/"public.json"; f.write_text(json.dumps(config),encoding="utf-8"); f.chmod(0o600)
        args = [a.flutter, "build", a.target, "--release", "--no-pub"]
        if a.target == "web":
            args.append("--no-web-resources-cdn")
        if config:
            args.append(f"--dart-define-from-file={f}")
        subprocess.run(args, cwd=root, check=True)
    if not output.is_file() or output.stat().st_size<=0:
        raise RuntimeError("Flutter did not leave the expected candidate artifact.")
    # Index fingerprint documents only the web entry. Retain a per-file manifest for entire web bundle.
    if a.target=="web":
        web=output.parent
        artifacts={str(f.relative_to(web)):sha256_file(f) for f in sorted(web.rglob("*")) if f.is_file()}
        if "assets/assets/utility/momo_worksheet.json" in artifacts or "assets/assets/utility/operator_menus.json" not in artifacts:
            raise RuntimeError("Web output contains stale or incomplete operator assets; run a clean checkout build.")
        if not {"_headers","momo-request/index.html","momo-request/request.js","momo-request/request.css","assets/assets/utility/payment_countries.json"} <= artifacts.keys():
            raise RuntimeError("Web output is missing the BioPay recipient page.")
    else:
        artifacts={APP_OUTPUTS[a.target]:sha256_file(output)}
    evidence={"source":rev,"target":a.target,"mode":mode,"state":"built_not_deployed",
        "public_config_sha256":{k:hashlib.sha256(v.encode()).hexdigest() for k,v in config.items()},
        "artifact_sha256":artifacts,"device_or_host_verification":"not_run"}
    if receipt is not None:
        with receipt.open("x",encoding="utf-8") as h:json.dump(evidence,h,indent=2)
    print("Mobio candidate built. No publishing or device/host acceptance performed.")

if __name__=="__main__":
    try:
        main()
    except (ValueError, json.JSONDecodeError) as e:
        raise SystemExit(e) from None
