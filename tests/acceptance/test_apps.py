"""Step definitions for apps/self_hosted_apps.feature (stacks/apps, ADH-019).

Runs on ubuntu-gpu itself: `mise run apps-acceptance`. Talks to the apps over
127.0.0.1, the LAN address and the tailnet name (pinned to this host's
Tailscale IP with curl --resolve, because MagicDNS is off on the host).
"""

import base64
import hashlib
import json
import re
import subprocess
import time
import uuid
from pathlib import Path

import pytest
from pytest_bdd import given, parsers, scenarios, then, when

REPO = Path(__file__).resolve().parents[2]
STACK = REPO / "stacks" / "apps"
DOCS = REPO / "stacks" / "workhub" / "site" / "content"

scenarios("apps")

pytestmark = pytest.mark.apps

ALL = ["--profile", "ai", "--profile", "admin"]
FRONT_ENDS = {
    "nextcloud": 8449, "collabora": 8450, "stirling-pdf": 8451, "changedetection": 8452,
    "ghostfolio": 8453, "gotenberg": 8454, "portainer": 8455, "langfuse-web": 8456, "langflow": 8457,
}
# Where each port may listen: "lo" = 127.0.0.1, "lan" = LAN IP, "ts" = Tailscale (tailscale serve).
ALLOWED = {
    8449: {"lo", "lan", "ts"}, 8450: {"lo", "ts"}, 8451: {"lo", "lan", "ts"}, 8452: {"lo", "lan", "ts"},
    8453: {"lo", "lan", "ts"}, 8454: {"lo"}, 8455: {"lo", "ts"}, 8456: {"lo", "lan", "ts"}, 8457: {"lo", "lan", "ts"},
}
APP_OF = [  # container service name prefix → app (network owner)
    ("nextcloud", "nextcloud"), ("collabora", "nextcloud"), ("stirling", "stirling"), ("gotenberg", "gotenberg"),
    ("changedetection", "watch"), ("sockpuppet", "watch"), ("ghostfolio", "ghostfolio"),
    ("langfuse", "langfuse"), ("langflow", "langflow"), ("portainer", "portainer"),
]


def sh(cmd, check=True, timeout=900, env=None, **kw):
    import os
    full_env = {**os.environ, **(env or {})}
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=full_env, **kw)
    if check and r.returncode != 0:
        raise AssertionError(f"{cmd!r} failed ({r.returncode}):\n{r.stdout}\n{r.stderr}")
    return r


def dc(*args, check=True, timeout=900):
    return sh(["docker", "compose", "--project-directory", str(STACK), *args], check=check, timeout=timeout)


def read_env():
    env = {}
    for line in (STACK / ".env").read_text().splitlines():
        if "=" in line and not line.lstrip().startswith("#"):
            k, v = line.split("=", 1)
            env[k] = v
    return env


@pytest.fixture(scope="module")
def env():
    e = read_env()
    e["TS_IP"] = sh(["tailscale", "ip", "-4"]).stdout.split()[0]
    return e


def url(env, port, path="/", where="ts"):
    if where == "ts":
        return f"https://{env['TS_HOST']}:{port}{path}"
    if where == "lan":
        return f"http://{env['LAN_IP']}:{port}{path}"
    return f"http://127.0.0.1:{port}{path}"


def curl(env, u, *args, check=False, timeout=60):
    port = re.search(r":(\d+)/", u + "/").group(1)
    cmd = ["curl", "-sS", "--max-time", str(timeout - 5), "--resolve", f"{env['TS_HOST']}:{port}:{env['TS_IP']}", *args, u]
    return sh(cmd, check=check, timeout=timeout)


def status(env, u, *args):
    r = curl(env, u, "-o", "/dev/null", "-w", "%{http_code} %{redirect_url}", *args)
    code, _, loc = r.stdout.partition(" ")
    return int(code or 0), loc.strip(), r.returncode


def running():
    return set(dc(*ALL, "ps", "--services", "--status", "running").stdout.split())


def existing():
    return set(dc(*ALL, "ps", "-a", "--services").stdout.split())


def names(text):
    return [n.strip() for n in text.split(",") if n.strip()]


def project_containers():
    out = sh(["docker", "ps", "-a", "--filter", "label=com.docker.compose.project=apps", "--format", "{{.ID}}"]).stdout.split()
    return json.loads(sh(["docker", "inspect", *out]).stdout) if out else []


def service(c):
    return c["Config"]["Labels"]["com.docker.compose.service"]


def nc_auth(env):
    return ["-u", f"{env['APPS_USER']}:{env['NEXTCLOUD_ADMIN_PASSWORD']}"]


@pytest.fixture
def ctx():
    c = {"cleanup": []}
    yield c
    for fn in reversed(c["cleanup"]):
        try:
            fn()
        except Exception:  # cleanup is best effort
            pass


# ---------------------------------------------------------------- lifecycle

@given("only the always-on apps are up")
def always_on_only():
    sh([str(STACK / "bin/down.sh"), "ai", "admin"])
    sh([str(STACK / "bin/up.sh")], timeout=1800)


@given("all apps are up")
def all_up():
    if {"langfuse-web", "langflow", "portainer", "nextcloud", "ghostfolio"} <= running():
        return
    sh([str(STACK / "bin/up.sh"), "ai", "admin", "--force"], timeout=1800)


@when("I start the ai and admin profiles")
def start_ai_admin():
    sh([str(STACK / "bin/up.sh"), "ai", "admin", "--force"], timeout=1800)


@when("I stop the ai profile")
def stop_ai():
    sh([str(STACK / "bin/down.sh"), "ai"])


@given("the host reports less available memory than the ai profile needs")
def low_memory(ctx):
    sh([str(STACK / "bin/down.sh"), "ai"])
    ctx["env"] = {"MEMCHECK_AVAILABLE_KB": str(1024 * 1024)}  # 1 GiB


@when("I start the ai profile")
def start_ai(ctx):
    ctx["result"] = sh([str(STACK / "bin/up.sh"), "ai"], check=False, env=ctx.get("env"), timeout=1800)


@then("it fails, says how much memory is needed and available, and starts nothing")
def refused(ctx):
    r = ctx["result"]
    assert r.returncode != 0
    assert "needs" in r.stderr and "available" in r.stderr, r.stderr
    assert not ({"langfuse-web", "langflow"} & existing())


@then(parsers.parse("these services are running: {services}"))
def are_running(services):
    missing = set(names(services)) - running()
    assert not missing, f"not running: {sorted(missing)}"


@then(parsers.parse("no container exists for: {services}"))
def none_exist(services):
    present = set(names(services)) & existing()
    assert not present, f"unexpectedly present: {sorted(present)}"


# ---------------------------------------------------------------- exposure

@then("ports 8449 to 8457 listen only where the port table allows")
def port_table(env):
    seen = {p: set() for p in ALLOWED}
    for line in sh(["ss", "-ltnH"]).stdout.splitlines():
        local = line.split()[3]
        addr, _, port = local.rpartition(":")
        if not port.isdigit() or int(port) not in seen:
            continue
        if "%tailscale0" in addr:
            seen[int(port)].add("ts")
        elif addr == "127.0.0.1":
            seen[int(port)].add("lo")
        elif addr == env["LAN_IP"]:
            seen[int(port)].add("lan")
        else:
            seen[int(port)].add(addr)
    assert seen == ALLOWED, f"listeners differ from the port table:\n{seen}"


@then("nothing in the apps project is published on 0.0.0.0")
def no_wildcard():
    for c in project_containers():
        for bindings in (c["NetworkSettings"]["Ports"] or {}).values():
            for b in bindings or []:
                assert b["HostIp"] not in ("", "0.0.0.0", "::"), f"{service(c)} publishes on {b}"


@then("only the app front ends publish ports")
def only_front_ends():
    publishers = {service(c) for c in project_containers()
                  if any(v for v in (c["NetworkSettings"]["Ports"] or {}).values())}
    assert publishers <= set(FRONT_ENDS), f"unexpected publishers: {publishers - set(FRONT_ENDS)}"


@then("the tailnet URL on port 8455 shows the Portainer login")
def portainer_ts(env):
    r = curl(env, url(env, 8455, "/"))
    assert r.returncode == 0 and "Portainer" in r.stdout
    code, _, _ = status(env, url(env, 8455, "/api/users/admin/check"))
    assert code == 204, f"admin user not initialised (got {code})"


@then(parsers.parse("the LAN address refuses port {port:d}"))
def lan_refuses(env, port):
    _, _, rc = status(env, url(env, port, "/", "lan"))
    assert rc == 7, f"LAN:{port} did not refuse the connection (curl rc {rc})"


# ---------------------------------------------------------------- auth

def _login_or_401(env, where):
    problems = []
    checks = [
        (8449, "/", lambda c, l: c in (301, 302, 303) and "login" in l),
        # Stirling-PDF serves its app shell publicly; every API call needs a login.
        (8451, "/api/v1/config/app-config", lambda c, l: c in (401, 403)),
        (8452, "/", lambda c, l: c in (301, 302, 303) and "login" in l),
        (8453, "/api/v1/user", lambda c, l: c in (401, 403)),
        (8456, "/api/public/traces", lambda c, l: c == 401),
        (8457, "/api/v1/flows/", lambda c, l: c in (401, 403)),
    ]
    if where == "ts":
        checks.append((8455, "/api/endpoints", lambda c, l: c == 401))
    for port, path, ok in checks:
        code, loc, rc = status(env, url(env, port, path, where))
        if not ok(code, loc):
            problems.append(f"{where} {port}{path}: {code} {loc} (rc {rc})")
    return problems


@then("every app URL on the LAN and on the tailnet answers with a login page or 401")
def all_need_login(env):
    problems = _login_or_401(env, "lan") + _login_or_401(env, "ts")
    # Langfuse renders its page shell for anyone and redirects to sign-in client-side;
    # the session must be empty and the data APIs closed (checked above).
    for where in ("lan", "ts"):
        session = curl(env, url(env, 8456, "/api/auth/session", where)).stdout.strip()
        if session not in ("{}", "null", ""):
            problems.append(f"{where} langfuse session not empty: {session[:80]}")
    assert not problems, "\n".join(problems)


@then("Nextcloud, Ghostfolio and Langfuse do not allow self-signup")
def no_signup(env):
    # Nextcloud has no self-signup unless the registration app is installed; check it isn't.
    code, _, _ = status(env, url(env, 8449, "/index.php/apps/registration/"), *nc_auth(env))
    assert code in (404, 302, 303), f"Nextcloud registration app answers {code}"
    info = json.loads(curl(env, url(env, 8453, "/api/v1/info"), check=True).stdout)
    assert "createUserAccount" not in info.get("globalPermissions", []), info.get("globalPermissions")
    r = curl(env, url(env, 8456, "/api/auth/signup"), "-X", "POST", "-H", "Content-Type: application/json",
             "-d", json.dumps({"name": "acceptance", "email": f"acc-{uuid.uuid4().hex[:6]}@example.com",
                               "password": "Sup3r-Secret-Passw0rd!"}))
    assert "Sign up is disabled" in r.stdout, r.stdout


@then("Langflow does not log in automatically")
def langflow_no_autologin(env):
    r = curl(env, url(env, 8457, "/api/v1/auto_login"), "-w", "\n%{http_code}")
    body, _, code = r.stdout.rpartition("\n")
    assert code == "403" and "disabled" in body.lower(), r.stdout


@then("Nextcloud on the LAN address serves plain http without redirecting to https")
def nc_lan_http(env):
    code, loc, _ = status(env, url(env, 8449, "/login", "lan"))
    assert code == 200, f"{code} {loc}"
    body = curl(env, url(env, 8449, "/login", "lan")).stdout
    assert f"https://{env['LAN_IP']}" not in body


@then("Nextcloud on the tailnet URL generates https links only")
def nc_ts_https(env):
    body = curl(env, url(env, 8449, "/login")).stdout
    assert 'id="body-login"' in body, "not the Nextcloud login page"
    assert f"http://{env['TS_HOST']}" not in body
    caps = json.loads(curl(env, url(env, 8449, "/ocs/v2.php/cloud/capabilities?format=json"),
                           "-H", "OCS-APIRequest: true", *nc_auth(env)).stdout)
    assert caps["ocs"]["meta"]["statuscode"] == 200


# ---------------------------------------------------------------- nextcloud photos + office

def dav(env, path, *args):
    return curl(env, url(env, 8449, f"/remote.php/dav/files/{env['APPS_USER']}/{path}"), *nc_auth(env), *args)


def file_id(env, path):
    body = dav(env, path, "-X", "PROPFIND", "-H", "Depth: 0",
               "--data", '<?xml version="1.0"?><d:propfind xmlns:d="DAV:" xmlns:oc="http://owncloud.org/ns"><d:prop><oc:fileid/></d:prop></d:propfind>').stdout
    return re.search(r"<oc:fileid>(\d+)</oc:fileid>", body).group(1)


@when("a HEIC photo is uploaded over WebDAV to Photos/iPhone on the tailnet URL")
def upload_heic(env, ctx, tmp_path):
    heic = tmp_path / f"acceptance-{uuid.uuid4().hex[:8]}.heic"
    sh(["uv", "run", "--no-project", "--with", "pillow", "--with", "pillow-heif", "python", "-c",
        "import sys,pillow_heif; from PIL import Image; pillow_heif.register_heif_opener();"
        "Image.new('RGB',(640,480),(200,80,40)).save(sys.argv[1], format='HEIF')", str(heic)])
    dav(env, "Photos", "-X", "MKCOL")
    dav(env, "Photos/iPhone", "-X", "MKCOL")
    r = dav(env, f"Photos/iPhone/{heic.name}", "-T", str(heic), "-w", "%{http_code}")
    assert r.stdout.strip()[-3:] in ("201", "204"), r.stdout
    ctx["photo"] = heic.name
    ctx["cleanup"].append(lambda: dav(env, f"Photos/iPhone/{heic.name}", "-X", "DELETE"))


@then("the photo is stored under the user's Photos/iPhone folder in the Nextcloud data directory")
def photo_on_disk(env, ctx):
    path = f"/var/www/html/data/{env['APPS_USER']}/files/Photos/iPhone/{ctx['photo']}"
    dc("exec", "-T", "nextcloud", "test", "-s", path)


@then("after the preview job runs a preview exists for it")
def photo_preview(env, ctx):
    fid = file_id(env, f"Photos/iPhone/{ctx['photo']}")
    # Run what the cron container's crontab runs, in that container, then look for the
    # preview on disk *before* asking the HTTP endpoint (which would generate one on demand).
    dc("exec", "-T", "-u", "www-data", "nextcloud-cron", "php", "/var/www/html/occ", "preview:pre-generate", "--no-interaction")
    found = dc("exec", "-T", "nextcloud-cron", "sh", "-c",
               f"find /var/www/html/data/appdata_*/preview -type d -name {fid} | head -1").stdout.strip()
    assert found, f"preview job produced nothing for file {fid}"
    r = curl(env, url(env, 8449, f"/index.php/core/preview?fileId={fid}&x=256&y=256&a=1"), *nc_auth(env),
             "-o", "/dev/null", "-w", "%{http_code} %{content_type}")
    assert r.stdout.startswith("200 image/"), r.stdout


@when("a docx in Nextcloud is opened for editing over the tailnet URL")
def open_docx(env, ctx, tmp_path):
    name = f"acceptance-{uuid.uuid4().hex[:8]}.docx"
    src = tmp_path / name
    sh(["uv", "run", "--no-project", "--with", "python-docx", "python", "-c",
        "import sys,docx; d=docx.Document(); d.add_paragraph('acceptance'); d.save(sys.argv[1])", str(src)])
    dav(env, name, "-T", str(src))
    ctx["cleanup"].append(lambda: dav(env, name, "-X", "DELETE"))
    ctx["docx"], ctx["fid"] = name, file_id(env, name)
    r = curl(env, url(env, 8449, "/index.php/apps/richdocuments/token"), *nc_auth(env), "-X", "POST",
             "-H", "Content-Type: application/json", "-H", "requesttoken: x", "-H", "OCS-APIRequest: true",
             "-d", json.dumps({"fileId": int(ctx["fid"])}), check=True)
    ctx["token"] = json.loads(r.stdout)


@then("the editor page points the browser at the Collabora tailnet URL")
def editor_url(env, ctx):
    assert ctx["token"].get("token"), ctx["token"]
    assert ctx["token"]["urlSrc"].startswith(f"https://{env['TS_HOST']}:8450/"), ctx["token"]["urlSrc"]
    disc = curl(env, url(env, 8450, "/hosting/discovery"), check=True).stdout
    assert f"https://{env['TS_HOST']}:8450/" in disc, "discovery doesn't advertise the tailnet URL"


CURL_IMAGE = "curlimages/curl:8.22.0"


def from_collabora(*curl_args, stdin=None):
    """curl from inside Collabora's network namespace (same source address as
    Collabora itself; the Collabora image has no shell or curl of its own)."""
    cid = dc("ps", "-q", "collabora").stdout.strip()
    return sh(["docker", "run", "--rm", "-i", "--network", f"container:{cid}", CURL_IMAGE, "-sS", *curl_args],
              input=stdin)


def wopi(env, ctx, suffix="", *args):
    u = f"http://nextcloud/index.php/apps/richdocuments/wopi/files/{ctx['fid']}{suffix}?access_token={ctx['token']['token']}"
    return from_collabora("-w", "\n%{http_code}", *args, u)


@then("Collabora can read the file from Nextcloud over the internal network")
def check_file_info(env, ctx):
    out = wopi(env, ctx).stdout
    body, _, code = out.rpartition("\n")
    assert code == "200", out
    assert json.loads(body)["BaseFileName"] == ctx["docx"]


@then("a save from Collabora is written back to the file")
def put_file(env, ctx):
    marker = f"saved-by-collabora-{uuid.uuid4().hex[:8]}".encode()
    out = from_collabora("-o", "/dev/null", "-w", "%{http_code}", "-X", "POST", "-H", "X-WOPI-Override: PUT",
                         "--data-binary", "@-",
                         f"http://nextcloud/index.php/apps/richdocuments/wopi/files/{ctx['fid']}/contents"
                         f"?access_token={ctx['token']['token']}", stdin=marker.decode()).stdout
    assert out.strip() == "200", out
    assert dav(env, ctx["docx"]).stdout.encode() == marker


@then("the Collabora admin console is not served on the tailnet URL")
def no_admin_console(env):
    code, _, _ = status(env, url(env, 8450, "/browser/dist/admin/admin.html"))
    assert code != 200, f"admin console answered {code}"


@then("Collabora refuses document conversion requests that don't come from Nextcloud")
def no_convert(env, tmp_path):
    f = tmp_path / "x.txt"
    f.write_text("hello")
    code, _, _ = status(env, url(env, 8450, "/cool/convert-to/pdf"), "-F", f"data=@{f}")
    assert code != 200, f"convert-to answered {code} through the tailnet"


# ---------------------------------------------------------------- gotenberg, changedetection

@when("a script on the host posts an HTML file to Gotenberg on 127.0.0.1")
def gotenberg_post(env, ctx, tmp_path):
    (tmp_path / "index.html").write_text("<html><body><h1>acceptance</h1></body></html>")
    out = tmp_path / "out.pdf"
    sh(["curl", "-sS", "-f", "-o", str(out), "-F", f"files=@{tmp_path / 'index.html'}",
        "http://127.0.0.1:8454/forms/chromium/convert/html"])
    ctx["pdf"] = out


@then("it receives a PDF")
def is_pdf(ctx):
    assert ctx["pdf"].read_bytes()[:5] == b"%PDF-"


# Needs internet: if quotes.toscrape.com is down this scenario fails for that reason
# (the snapshot then says so via last_error).
# A public page whose text exists only after JavaScript runs (the raw HTML has
# the quotes in a JS array, not in the markup). changedetection refuses private
# addresses by default (SSRF protection), and that stays on.
JS_PAGE = "https://quotes.toscrape.com/js/"
JS_TEXT = "The world as we have created it is a process of our thinking"


@when("a watch using the Playwright fetcher checks a page that renders its text with JavaScript")
def js_watch(env, ctx):
    data = json.loads(dc("exec", "-T", "changedetection", "cat", "/datastore/changedetection.json").stdout)
    key = data["settings"]["application"]["api_access_token"]
    api = "http://127.0.0.1:8452/api/v1"
    hdr = ["-H", f"x-api-key: {key}", "-H", "Content-Type: application/json"]
    r = sh(["curl", "-sS", "-f", *hdr, "-X", "POST", f"{api}/watch",
            "-d", json.dumps({"url": JS_PAGE, "fetch_backend": "html_webdriver"})])
    watch = json.loads(r.stdout)["uuid"]
    ctx["cleanup"].append(lambda: sh(["curl", "-sS", *hdr, "-X", "DELETE", f"{api}/watch/{watch}"], check=False))
    text, err = "", None
    for _ in range(36):
        time.sleep(5)
        hist = json.loads(sh(["curl", "-sS", *hdr, f"{api}/watch/{watch}/history"]).stdout or "{}")
        if hist:
            text = sh(["curl", "-sS", *hdr, f"{api}/watch/{watch}/history/latest"]).stdout
            break
        err = json.loads(sh(["curl", "-sS", *hdr, f"{api}/watch/{watch}"]).stdout).get("last_error")
    ctx["snapshot"] = text or f"(no snapshot; last_error={err})"


@then("the snapshot contains the JavaScript-rendered text")
def js_rendered(ctx):
    assert JS_TEXT in ctx["snapshot"], ctx["snapshot"][:500]


# ---------------------------------------------------------------- langfuse

def garage(*args):
    cid = sh(["docker", "ps", "-q", "--filter", "label=com.docker.compose.project=workhub",
              "--filter", "label=com.docker.compose.service=s3"]).stdout.strip()
    return sh(["docker", "exec", "-e", "RUST_LOG=warn", cid, "/garage", *args])


@when("a trace is ingested through the Langfuse API with the initial project's keys")
def ingest(env, ctx):
    ctx["objects_before"] = garage_objects()
    ctx["trace"] = trace = uuid.uuid4().hex
    batch = {"batch": [{"id": uuid.uuid4().hex, "type": "trace-create",
                        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S.000Z", time.gmtime()),
                        "body": {"id": trace, "name": "acceptance", "input": {"q": "ping"}, "output": {"a": "pong"}}}]}
    r = curl(env, url(env, 8456, "/api/public/ingestion"), "-u", f"{env['LANGFUSE_PUBLIC_KEY']}:{env['LANGFUSE_SECRET_KEY']}",
             "-H", "Content-Type: application/json", "-d", json.dumps(batch), "-w", "\n%{http_code}")
    assert r.stdout.strip().endswith("207") or r.stdout.strip().endswith("200"), r.stdout


@then("the trace can be read back through the API")
def trace_back(env, ctx):
    for _ in range(30):
        code, _, _ = status(env, url(env, 8456, f"/api/public/traces/{ctx['trace']}"),
                            "-u", f"{env['LANGFUSE_PUBLIC_KEY']}:{env['LANGFUSE_SECRET_KEY']}")
        if code == 200:
            return
        time.sleep(4)
    raise AssertionError(f"trace {ctx['trace']} not readable (last {code})")


def garage_objects():
    info = garage("bucket", "info", "langfuse").stdout
    m = re.search(r"Objects:\s+(\d+)", info)
    assert m, info
    return int(m.group(1))


@then("event objects appear in Garage bucket langfuse")
def events_in_garage(ctx):
    for _ in range(15):  # the worker writes the event file asynchronously
        if garage_objects() > ctx["objects_before"]:
            return
        time.sleep(4)
    raise AssertionError(f"no new objects in bucket langfuse (still {ctx['objects_before']})")


def s3(env, *args, endpoint=None):
    script = (
        "import sys,json,boto3; from botocore.config import Config\n"
        "c=boto3.client('s3',endpoint_url=sys.argv[1],region_name='garage',aws_access_key_id=sys.argv[2],"
        "aws_secret_access_key=sys.argv[3],config=Config(s3={'addressing_style':'path'},signature_version='s3v4'))\n"
        "op=sys.argv[4]\n"
        "if op=='presign': print(c.generate_presigned_url('put_object',Params={'Bucket':'langfuse','Key':sys.argv[5]},ExpiresIn=300))\n"
        "elif op=='delete': c.delete_object(Bucket='langfuse',Key=sys.argv[5])\n"
        "elif op=='list':\n"
        "  try: c.list_objects_v2(Bucket=sys.argv[5]); print('ALLOWED')\n"
        "  except Exception as e: print(type(e).__name__, str(e)[:120])\n")
    return sh(["uv", "run", "--no-project", "--with", "boto3", "python", "-c", script,
               endpoint or f"http://{env['LAN_IP']}:8447", env["LANGFUSE_S3_ACCESS_KEY_ID"],
               env["LANGFUSE_S3_SECRET_ACCESS_KEY"], *args])


@then("a presigned upload through the tailnet S3 URL succeeds with the langfuse key")
def presigned(env):
    env = {**env, **read_env()}
    key = f"media/acceptance-{uuid.uuid4().hex[:8]}.txt"
    signed = s3(env, "presign", key, endpoint=f"https://{env['TS_HOST']}:8447").stdout.strip()
    r = curl(env, signed, "-X", "PUT", "--data-binary", "acceptance", "-o", "/dev/null", "-w", "%{http_code}")
    s3(env, "delete", key)
    assert r.stdout.strip() == "200", r.stdout


@then("the langfuse key is denied on every other bucket")
def denied_elsewhere(env):
    env = {**env, **read_env()}
    buckets = [l.split()[2] for l in garage("bucket", "list").stdout.splitlines()[1:] if len(l.split()) >= 3]
    for b in buckets:
        if b == "langfuse":
            continue
        out = s3(env, "list", b).stdout
        assert "ALLOWED" not in out, f"langfuse key can list {b}"


# ---------------------------------------------------------------- isolation, limits

def app_of(svc):
    for prefix, app in APP_OF:
        if svc.startswith(prefix):
            return app
    raise AssertionError(f"unknown service {svc}")


@then("no two apps share a network")
def networks_per_app():
    owners = {}
    for c in project_containers():
        for net in c["NetworkSettings"]["Networks"]:
            owners.setdefault(net, set()).add(app_of(service(c)))
    shared = {n: a for n, a in owners.items() if len(a) > 1}
    assert not shared, f"shared networks: {shared}"


@then("each database container is reachable only from its own app's network")
def db_networks():
    for c in project_containers():
        svc = service(c)
        if svc.endswith(("-db", "-redis", "-clickhouse")):
            nets = list(c["NetworkSettings"]["Networks"])
            assert len(nets) == 1, f"{svc} is on {nets}"


@then("no apps container is attached to a workhub network")
def no_workhub():
    for c in project_containers():
        assert not any(n.startswith("workhub") for n in c["NetworkSettings"]["Networks"]), service(c)


@then("every container in the apps project has a memory limit")
def mem_limits():
    missing = [service(c) for c in project_containers() if not c["HostConfig"]["Memory"]]
    assert not missing, f"no memory limit: {missing}"


# ---------------------------------------------------------------- re-runs

def rich_settings():
    return {k: dc("exec", "-T", "-u", "www-data", "nextcloud", "php", "occ", "config:app:get", "richdocuments", k).stdout.strip()
            for k in ("wopi_url", "public_wopi_url", "wopi_callback_url")}


def ghostfolio_users():
    return dc("exec", "-T", "ghostfolio-db", "psql", "-U", "ghostfolio", "-d", "ghostfolio", "-tAc",
              'SELECT count(*) FROM "User"').stdout.strip()


@when("I run apps-env and apps-setup again")
def rerun(ctx):
    ctx["rich"], ctx["gf_users"] = rich_settings(), ghostfolio_users()
    ctx["before"] = hashlib.sha256((STACK / ".env").read_bytes()).hexdigest()
    ctx["env_rerun"] = sh([str(STACK / "bin/init-env.sh")], check=False)
    sh([str(STACK / "bin/setup.sh"), "all"], timeout=1800)


@then("apps-env refuses to overwrite .env")
def env_refused(ctx):
    assert ctx["env_rerun"].returncode != 0 and "already exists" in ctx["env_rerun"].stderr


@then("there is still one langfuse Garage key, one Ghostfolio user and the same Collabora settings")
def nothing_duplicated(ctx):
    keys = [l for l in garage("key", "list").stdout.splitlines() if re.search(r"\slangfuse\s", l + " ")]
    assert len(keys) == 1, f"expected one Garage key named langfuse: {keys}"
    assert ghostfolio_users() == ctx["gf_users"] == "1", "Ghostfolio user count changed or isn't 1"
    assert rich_settings() == ctx["rich"], "Collabora settings changed on re-run"


@then(".env, the Ghostfolio token and the Langfuse key are unchanged")
def env_unchanged(ctx):
    assert hashlib.sha256((STACK / ".env").read_bytes()).hexdigest() == ctx["before"]


# ---------------------------------------------------------------- docs

APPS_DOCS = ["nextcloud", "stirling-pdf", "gotenberg", "changedetection", "ghostfolio", "langfuse", "langflow", "portainer"]


@then("the docs site has a page for each app with purpose, URL, first login and examples")
def app_pages():
    for app in APPS_DOCS:
        page = DOCS / "apps" / f"{app}.md"
        assert page.exists(), f"missing {page}"
        text = page.read_text()
        for heading in ("## What it's for", "## First login", "## Examples"):
            assert heading in text, f"{page.name} lacks '{heading}'"
        assert "{{< url" in text or "127.0.0.1" in text, f"{page.name} has no URL"


@then("the port map, Which tool when and Operations pages mention every app")
def overview_pages():
    for rel in ("operations.md", "services/choosing.md", "apps/_index.md"):
        text = (DOCS / rel).read_text().lower()
        for app in ("nextcloud", "stirling", "gotenberg", "changedetection", "ghostfolio", "langfuse", "langflow", "portainer"):
            assert app in text, f"{rel} doesn't mention {app}"
