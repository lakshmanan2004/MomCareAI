"""Opt-in live service integration. No credentials on disk or in diagnostics."""
import secrets
import sys
import traceback
from datetime import date, datetime, timedelta, timezone

import requests
from fastapi.testclient import TestClient
from firebase_admin import auth
from google.auth.transport.requests import AuthorizedSession

from app.main import app
from app.services.firebase import initialize_firebase, get_firestore_client
from app.services.storage_service import StorageService


def client_key():
    firebase = initialize_firebase()
    with AuthorizedSession(firebase.credential.get_credential()) as session:
        root = "https://firebase.googleapis.com/v1beta1/"
        project = firebase.project_id
        apps = session.get(f"{root}projects/{project}/webApps", timeout=15).json()["apps"]
        assert len(apps) == 1
        config = session.get(root + apps[0]["name"] + "/config", timeout=15).json()
        assert config["projectId"] == project
        return config["apiKey"]


def device_check(api, tokens, fid, attachment, revoke):
    # No general proxy or Firebase tokens on the phone. Only the synthetic
    # family's GET requests are admitted over a temporary USB loopback tunnel.
    import os
    import subprocess
    import time
    from http.server import BaseHTTPRequestHandler, HTTPServer
    from pathlib import Path
    from urllib.parse import urlsplit

    adb = str(Path(os.environ["LOCALAPPDATA"]) / "Android/Sdk/platform-tools/adb.exe")
    package = "com.example.momcareai.phase2qa"
    allowed = {"users/profile", f"families/{fid}", f"families/{fid}/sharing",
               f"families/{fid}/pregnancy", "health-records", attachment}
    seen = set()
    result = []

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            url = urlsplit(self.path)
            role, _, path = url.path.lstrip("/").partition("/")
            status, body, mime = 200, b"{}", "application/json"
            if role in ("mom", "dad") and path in allowed:
                res = api.get("/api/v1/" + path, params=url.query,
                              headers={"Authorization": "Bearer " + tokens[role]})
                status, body, mime = res.status_code, res.content, res.headers["content-type"]
                seen.add((role, path, status))
                print("Android", role, path.split("/")[-1] if path != f"families/{fid}" else "family", status)
            elif role == "check" and path == "revoke" and ("dad", attachment, 200) in seen:
                revoke()
            elif role == "check" and path in ("passed", "failed"):
                result.append(path)
            else:
                status = 403
            self.send_response(status)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    def command(*args):
        subprocess.run([adb, *args], timeout=15, check=True, stdout=subprocess.DEVNULL)

    port = "tcp:18947"
    with HTTPServer(("127.0.0.1", 18947), Handler) as server:
        server.timeout = 2
        command("reverse", "--no-rebind", port, port)
        try:
            command("shell", "am", "start", "-n", package + "/com.example.momcareai.MainActivity")
            until = time.monotonic() + 110
            while not result and time.monotonic() < until:
                server.handle_request()
            assert result == ["passed"] and ("dad", attachment, 403) in seen
            print("PASS Android Flutter repositories, private setup isolation, shared PDF, revocation and reset")
        finally:
            command("reverse", "--remove", port)
            command("shell", "am", "force-stop", package)


def run():
    key = client_key()
    db = get_firestore_client()
    batch_id = secrets.token_hex(12)
    users, tokens = {}, {}
    photos = set()
    password = secrets.token_urlsafe(32) + "aA9!"
    api = TestClient(app)

    def sign_in(role):
        result = requests.post(
            "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword",
            params={"key": key}, timeout=15,
            json={"email": users[role].email, "password": password, "returnSecureToken": True},
        )
        assert result.status_code == 200, f"sign in HTTP {result.status_code}"
        assert result.json()["localId"] == users[role].uid
        tokens[role] = result.json()["idToken"]
        try:
            auth.verify_id_token(tokens[role])
        except auth.InvalidIdTokenError as exc:
            # A newly minted token can be a second ahead of the local clock.
            if "too early" not in str(exc).lower():
                raise
            import time
            time.sleep(2)
            auth.verify_id_token(tokens[role])

    def call(role, method, path, body=None, expected=200, **kwargs):
        response = api.request(method, "/api/v1/" + path,
                               headers={"Authorization": "Bearer " + tokens[role]},
                               json=body, **kwargs)
        assert response.status_code == expected, f"{method} {path.split('/')[-1].split('?')[0]} HTTP {response.status_code} expected {expected}"
        return response

    def cleanup():
        mom = users.get("mom")
        if mom:
            for doc in db.collection("health_records").where("owner_uid", "==", mom.uid).stream():
                path = (doc.to_dict().get("attachment") or {}).get("storage_path")
                if path:
                    assert path.startswith(f"health_records/{mom.uid}/{doc.id}/")
                    StorageService.delete_attachment(path)
                doc.reference.delete()
            for doc in db.collection("family_invitations").where("created_by_uid", "==", mom.uid).stream():
                doc.reference.delete()
            for doc in db.collection("families").where("mom_uid", "==", mom.uid).stream():
                assert doc.to_dict().get("dad_uid") in (None, *(u.uid for u in users.values()))
                for collection in ("pregnancy_profiles", "family_sharing"):
                    db.collection(collection).document(doc.id).delete()
                doc.reference.delete()
        for path in photos:
            StorageService.delete_attachment(path)
        for user in users.values():
            assert user.uid.startswith("qa-" + batch_id)
            ref = db.collection("users").document(user.uid)
            from app.services import memory_media
            for item in ref.collection("memory_files").stream():
                memory_media.remove(ref, item.id)
            for item in ref.collection("care").stream():
                item.reference.delete()
            for visit in ref.collection("appointments").stream():
                visit.reference.delete()
            ref.delete()
            auth.delete_user(user.uid)
        print("Cleanup completed", len(users), "synthetic accounts")

    try:
        for role in ("mom", "dad", "outside"):
            users[role] = auth.create_user(uid=f"qa-{batch_id}-{role}",
                email=f"qa-{batch_id}-{role}@example.com", password=password, email_verified=True)
            sign_in(role)
            call(role, "POST", "users/profile", {"display_name": "Synthetic " + role,
                 "role": "mom" if role == "mom" else "dad"})
            call(role, "PATCH", "users/profile", {"city": "Chennai"})
        call("mom", "PATCH", "users/profile", {"pregnancy_setup_completed": True})
        sign_in("mom")
        profile = call("mom", "GET", "users/profile").json()
        assert profile["pregnancy_setup_completed"] and not profile.get("family_id")
        fid = call("mom", "POST", "families/", {}).json()["family"]["family_id"]
        family = "families/" + fid
        pregnancy = family + "/pregnancy"
        today = datetime.now(timezone.utc).date()
        lmp = today - timedelta(days=283)
        result = call("mom", "POST", pregnancy, {"last_menstrual_period": str(lmp), "setup_details": {"notes": "private"}}).json()["profile"]
        assert result["expected_due_date"] == str(lmp + timedelta(days=280))
        assert result["pregnancy_progress"]["remaining_days"] == 0 and not result.get("actual_delivery_date")
        due = str(today - timedelta(days=1))
        call("mom", "PATCH", pregnancy, {"expected_due_date": due})
        sign_in("mom")
        assert call("mom", "GET", pregnancy).json()["profile"]["expected_due_date"] == due
        print("PASS solo setup, overdue, corrected estimate and fresh login")
        payload = {"partner_email": users["dad"].email}
        def invite():
            return call("mom", "POST", "families/", payload).json()["invitation"]["invitation_id"]
        def respond(action, iid, expected=200):
            call("dad", "POST", "families/invitations/" + action + "?invitation_id=" + iid, expected=expected)
        first = invite()
        call("mom", "POST", "families/", payload, 409)
        assert call("dad", "GET", "families/invitations/current").json()["invitation_id"] == first
        inbox = call("dad", "GET", "notifications").json()["notifications"]
        assert inbox[0]["kind"] == "invitation"
        respond("reject", first)
        respond("accept", first, 404)
        expired = invite()
        ref = db.collection("family_invitations").document(expired)
        assert ref.get().to_dict()["created_by_uid"] == users["mom"].uid
        ref.update({"expires_at": datetime.now(timezone.utc) - timedelta(seconds=2)})
        respond("accept", expired, 404)
        fresh = invite()
        respond("accept", fresh)
        respond("accept", fresh, 409)
        sign_in("dad")
        for role in ("mom", "dad"):
            profile = call(role, "GET", "users/profile").json()
            assert profile["city"] == "Chennai" and profile["family_id"] == fid
        print("PASS invite, duplicate, reject, forced expiry, accept and synchronized profiles")
        visit = {"id": "appt_" + batch_id, "doctor_name": "QA doctor", "hospital_name": "QA Clinic",
                 "type": "other", "date_time": (datetime.now(timezone.utc) + timedelta(days=3)).isoformat(),
                 "reminder": "hour1", "notes": "private"}
        for _ in range(2):
            call("mom", "POST", "appointments", visit, 201)
        sign_in("mom")
        assert len(call("mom", "GET", "reminders").json()["reminders"]) == 1
        assert len(call("mom", "GET", "users/mom/dashboard").json()["appointments"]) == 1
        assert not call("outside", "GET", "users/dad/dashboard").json()["appointments"]
        assert not call("dad", "GET", "users/dad/dashboard").json()["appointments"]
        call("mom", "PATCH", family + "/sharing", {"appointments": True})
        shared = call("dad", "GET", "users/dad/dashboard").json()["next_appointment"]
        assert shared["id"] == visit["id"] and "notes" not in shared
        path = "appointments/" + visit["id"]
        call("dad", "PATCH", path, visit, 403)
        call("mom", "PATCH", path, {**visit, "status": "cancelled"})
        assert not call("dad", "GET", "users/dad/dashboard").json()["appointments"]
        assert not call("mom", "GET", "reminders").json()["reminders"]
        call("mom", "DELETE", path)
        assert not call("mom", "GET", "appointments").json()["appointments"]
        print("PASS Firestore appointments, role dashboards, duplicate retry, redaction and reminder cancellation")
        task = call("mom", "POST", "tasks", {"title": "QA task"}, 201).json()["tasks"][0]
        task_path = "tasks/" + task["id"]
        call("outside", "PATCH", task_path + "/completion", {"completed": True}, 403)
        call("dad", "PATCH", task_path, {"title": "denied"}, 403)
        inbox = call("dad", "GET", "notifications").json()["notifications"]
        assert inbox[0]["kind"] == "task"
        call("dad", "PATCH", "notifications", {"ids": [inbox[0]["id"]], "state": "read"})
        sign_in("dad")
        assert call("dad", "GET", "notifications").json()["notifications"][0]["read"]
        call("dad", "PATCH", task_path + "/completion", {"completed": True})
        summary = call("mom", "GET", "users/mom/dashboard").json()
        assert summary["tasks"][0]["completed"] and summary["notifications"][0]["kind"] == "completed"
        call("mom", "PATCH", "notifications/preferences", {"appointments": True, "family": False})
        assert not call("mom", "GET", "notifications").json()["notifications"]
        print("PASS invite and task notifications, read state across login, Dad completion, Mom dashboard and preferences")
        call("dad", "GET", pregnancy, expected=403)
        sharing = family + "/sharing"
        call("mom", "PATCH", sharing, {"pregnancy_profile": True, "health_records": True})
        assert call("dad", "GET", pregnancy).json()["profile"]["expected_due_date"] == due
        record = call("mom", "POST", "health-records", {"title": "QA " + batch_id,
            "category": "lab_reports", "record_date": str(today)}, expected=201).json()["record"]
        detail = "health-records/" + record["record_id"]
        file = detail + "/attachment"
        content = b"%PDF-1.4\n"
        offsets = []
        drawing = b"0 0 1 rg 10 10 100 50 re f\n"
        for index, obj in enumerate([
            b"<< /Type /Catalog /Pages 2 0 R >>",
            b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] /Resources << >> /Contents 4 0 R >>",
            b"<< /Length %d >>\nstream\n" % len(drawing) + drawing + b"endstream",
        ], 1):
            offsets.append(len(content))
            content += b"%d 0 obj\n" % index + obj + b"\nendobj\n"
        xref = len(content)
        content += b"xref\n0 5\n0000000000 65535 f \n"
        content += b"".join(b"%010d 00000 n \n" % offset for offset in offsets)
        content += b"trailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n%d\n" % xref + b"%%EOF"
        call("mom", "POST", file, files={"file": ("qa.pdf", content, "application/pdf")})
        assert len(call("dad", "GET", "health-records").json()["records"]) == 1
        assert not call("dad", "GET", detail).json()["record"].get("owner_uid")
        assert call("dad", "GET", file).content == content
        for method, path, data in [("PATCH", detail, {"title": "Denied"}), ("DELETE", detail, None),
                                   ("DELETE", file, None), ("PATCH", sharing, {"health_records": True})]:
            call("dad", method, path, data, 403)
        call("outside", "GET", file, expected=403)
        def revoke():
            call("mom", "PATCH", sharing, {"health_records": False, "pregnancy_profile": False})
        if "--android" in sys.argv:
            device_check(api, tokens, fid, file, revoke)
        else:
            revoke()
        for path in ("health-records", detail, file, pregnancy):
            call("dad", "GET", path, expected=403)
        print("PASS shared records, Supabase attachment, write denial, outsider denial and revocation")
        call("mom", "PATCH", sharing, {"health_records": True})
        call("outside", "POST", family + "/unlink", expected=403)
        call("dad", "POST", family + "/unlink")
        assert not call("dad", "GET", "users/profile").json().get("family_id")
        respond("accept", invite())
        assert not call("dad", "GET", "tasks").json()["tasks"]
        call("dad", "GET", file, expected=403)
        call("mom", "POST", family + "/unlink")
        assert call("mom", "GET", pregnancy).json()["profile"]["expected_due_date"] == due
        print("PASS unlink both roles, relink without inherited consent, Mom history retained")
        change = {"uid": users["mom"].uid, "revision": 0, "data": {
            "checkIns": [], "journalEntries": [], "babyCareRecords": [],
            "vaccinations": [], "babyName": "Synthetic"}}
        call("dad", "GET", "care", None, 403)
        call("mom", "PATCH", "care/postpartum", change, 409)
        delivery = {"confirmed": True, "actual_delivery_date": str(today)}
        call("dad", "POST", "users/delivery", delivery, 403)
        call("mom", "POST", "users/delivery", {**delivery, "confirmed": False}, 422)
        call("mom", "POST", "users/delivery", delivery)
        sign_in("mom")
        for _ in range(2):
            assert call("mom", "PATCH", "care/postpartum", change).json()["revision"] == 1
        change["data"]["babyName"] = "Stale"
        call("mom", "PATCH", "care/postpartum", change, 409)
        assert call("mom", "GET", "care").json()["sections"]["postpartum"]["data"]["babyName"] == "Synthetic"
        print("PASS private care, delivery gate, retry, stale revision and Dad denial")
        assert call("mom", "GET", "users/profile").json()["actual_delivery_date"] == str(today)
        history = call("mom", "GET", pregnancy).json()["profile"]
        assert history["actual_delivery_date"] == str(today) and history["expected_due_date"] == due
        print("PASS explicit delivery, preserved estimate and login restoration")
        import base64
        png = base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")
        private = {
            "delivery": {"contacts": [], "items": [], "birthPlan": {"preferredHospital": "Synthetic",
                "doctorName": "", "emergencyContactDetails": "", "birthPreferences": "", "additionalNotes": ""}},
            "wellness": {"mealEntries": [], "waterEntries": [{"id": "w", "glasses": 1,
                "recordedAt": "2026-01-01T00:00:00Z"}], "exerciseSessions": [], "moodEntries": [],
                "kickSessions": [], "doctorQuestions": [], "waterTarget": 7, "defaultReminder": "none"}}
        for section, data in private.items():
            call("mom", "PATCH", "care/" + section, {"uid": users["mom"].uid, "revision": 0, "data": data})
        sign_in("mom")
        restored = call("mom", "GET", "care").json()["sections"]
        for section, data in private.items():
            assert restored[section]["data"] == data
        print("PASS delivery planning and wellness across sign-in")
        change = {"uid": users["mom"].uid, "revision": 0, "data": {
            "tasks": [], "memories": [{"id": "m", "title": "Synthetic", "description": "",
            "category": "other", "date": str(today), "photos": [{"id": "photo_1", "fileName": "one.png"}]}]},
            "photos": {"photo_1": base64.b64encode(png).decode()}}
        for _ in range(2):
            assert call("mom", "PATCH", "care/memories", change).json()["revision"] == 1
        url = "care/memories/photos/photo_1"
        sign_in("mom")
        assert call("mom", "GET", url).content == png
        call("dad", "GET", url, expected=403)
        call("outside", "GET", url, expected=403)
        change.update(revision=1, photos={}, data={"memories": [], "tasks": []})
        call("mom", "PATCH", "care/memories", change)
        call("mom", "GET", url, expected=404)
        print("PASS private photo retry, retrieval, isolation and removal")
        for role in ("mom", "dad"):
            path = StorageService.avatar_path(users[role].uid)
            photos.add(path)
            url = "users/profile/photo"
            for _ in range(2):
                call(role, "POST", url, files={"file": ("avatar.png", png, "image/png")})
            sign_in(role)
            assert call(role, "GET", "users/profile").json()["has_profile_photo"]
            assert call(role, "GET", url).content == png
            call("outside", "GET", url, expected=404)
            call(role, "DELETE", url)
            assert not call(role, "GET", "users/profile").json()["has_profile_photo"]
            photos.remove(path)
        print("PASS both private avatars, replacement, sign-in persistence and removal")
    finally:
        cleanup()
        api.close()


if __name__ == "__main__" and sys.argv[1:] in (["--synthetic"], ["--synthetic", "--android"]):
    try:
        run()
    except Exception as exc:
        print("FAILED", type(exc).__name__, str(exc) if isinstance(exc, AssertionError) else "",
              [(f.name, f.lineno) for f in traceback.extract_tb(exc.__traceback__)[-6:]])
        sys.exit(1)
