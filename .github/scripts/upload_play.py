#!/usr/bin/env python3
"""Hand a bundle from build_play.sh to Google Play.

    upload_play.py --check                    may this key reach the app?
    upload_play.py BUNDLE.aab [--track internal] [--status draft] [--notes NOTES.json]

PLAY_SERVICE_ACCOUNT names the service account's JSON key. It is a password to
a Play account: it stays outside this repository, which is public.

NOTES.json is what is new, by language: {"de-DE": "...", "en-US": "..."}, 500
characters each at most.

The default is the internal track, as a draft: it reaches nobody until a person
presses the button in the Console. Google takes nothing but drafts by this road
until the app has been published once, and it cannot create an app at all --
that, and the first questionnaires, are the Console's. An upload is one "edit",
which is all there or not at all; one that fails is thrown away.

Standard library and the openssl command only, so it runs where the build does.
"""

import argparse
import base64
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

PACKAGE = "at.movingbytes.swordknight"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
ROOT = "https://androidpublisher.googleapis.com"
APP = f"/androidpublisher/v3/applications/{PACKAGE}/edits"


def call(method, url, token=None, body=None, kind="application/json"):
    headers = {"Content-Type": kind}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    request = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=600) as answer:
            text = answer.read()
            return json.loads(text) if text else {}
    except urllib.error.HTTPError as error:
        said = error.read().decode(errors="replace")
        try:
            said = json.loads(said)["error"]
            said = said.get("message", said) if isinstance(said, dict) else said
        except (ValueError, KeyError):
            pass
        raise SystemExit(f"error: Google answered {error.code}: {said}") from None


def log_in(path):
    with open(path, encoding="utf-8") as file:
        key = json.load(file)

    def b64(data):
        return base64.urlsafe_b64encode(data).rstrip(b"=")

    now = int(time.time())
    claim = {"iss": key["client_email"], "scope": SCOPE, "aud": key["token_uri"],
             "iat": now, "exp": now + 1800}
    head = {"alg": "RS256", "typ": "JWT"}
    text = b".".join(b64(json.dumps(part).encode()) for part in (head, claim))
    with tempfile.NamedTemporaryFile("w", suffix=".pem") as pem:  # made 0600
        pem.write(key["private_key"])
        pem.flush()
        signed = subprocess.run(["openssl", "dgst", "-sha256", "-sign", pem.name],
                                input=text, capture_output=True, check=True).stdout
    body = urllib.parse.urlencode({
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "assertion": (text + b"." + b64(signed)).decode()}).encode()
    return call("POST", key["token_uri"], body=body,
                kind="application/x-www-form-urlencoded")["access_token"]


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("bundle", nargs="?")
    ask.add_argument("--check", action="store_true")
    ask.add_argument("--track", default="internal")
    ask.add_argument("--status", default="draft", choices=["draft", "completed"])
    ask.add_argument("--notes")
    args = ask.parse_args()
    if bool(args.bundle) == args.check:
        ask.error("give a bundle, or --check")
    path = os.environ.get("PLAY_SERVICE_ACCOUNT")
    if not path:
        ask.error("PLAY_SERVICE_ACCOUNT is not set")

    notes = {}
    if args.notes:
        with open(args.notes, encoding="utf-8") as file:
            notes = json.load(file)
        for language, text in notes.items():
            if len(text) > 500:
                ask.error(f"the notes in {language} are {len(text)} characters, 500 are allowed")

    token = log_in(path)
    print("logged in")
    edit = call("POST", ROOT + APP, token, b"{}")["id"]
    here = f"{ROOT}{APP}/{edit}"
    done = False
    try:
        if args.check:
            print(f"this key can edit {PACKAGE}")
            return
        with open(args.bundle, "rb") as file:
            code = call("POST", f"{ROOT}/upload{APP}/{edit}/bundles?uploadType=media", token,
                        file.read(), "application/octet-stream")["versionCode"]
        release = {"versionCodes": [str(code)], "status": args.status}
        if notes:
            release["releaseNotes"] = [{"language": language, "text": text}
                                       for language, text in notes.items()]
        call("PUT", f"{here}/tracks/{args.track}", token,
             json.dumps({"track": args.track, "releases": [release]}).encode())
        call("POST", f"{here}:commit", token, b"")
        done = True
        print(f"build {code} is on the {args.track} track, {args.status}")
    finally:
        if not done:
            call("DELETE", here, token)


if __name__ == "__main__":
    sys.exit(main())
