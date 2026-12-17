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


def run():
    key = client_key()
    db = get_firestore_client()
    batch_id = secrets.token_hex(12)
    users, tokens = {}, {}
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
        for user in users.values():
            assert user.uid.startswith("qa-" + batch_id)
            db.collection("users").document(user.uid).delete()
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
        result = call("mom", "POST", pregnancy, {"last_menstrual_period": str(lmp)}).json()["profile"]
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
        call("dad", "GET", pregnancy, expected=403)
        sharing = family + "/sharing"
        call("mom", "PATCH", sharing, {"pregnancy_profile": True, "health_records": True})
        assert call("dad", "GET", pregnancy).json()["profile"]["expected_due_date"] == due
        record = call("mom", "POST", "health-records", {"title": "QA " + batch_id,
            "category": "lab_reports", "record_date": str(today)}, expected=201).json()["record"]
        detail = "health-records/" + record["record_id"]
        file = detail + "/attachment"
        content = b"%PDF-1.4\n% synthetic test\n%%EOF"
        call("mom", "POST", file, files={"file": ("qa.pdf", content, "application/pdf")})
        assert len(call("dad", "GET", "health-records").json()["records"]) == 1
        assert not call("dad", "GET", detail).json()["record"].get("owner_uid")
        assert call("dad", "GET", file).content == content
        for method, path, data in [("PATCH", detail, {"title": "Denied"}), ("DELETE", detail, None),
                                   ("DELETE", file, None), ("PATCH", sharing, {"health_records": True})]:
            call("dad", method, path, data, 403)
        call("outside", "GET", file, expected=403)
        call("mom", "PATCH", sharing, {"health_records": False, "pregnancy_profile": False})
        for path in ("health-records", detail, file, pregnancy):
            call("dad", "GET", path, expected=403)
        print("PASS shared records, Supabase attachment, write denial, outsider denial and revocation")
        call("mom", "PATCH", sharing, {"health_records": True})
        call("outside", "POST", family + "/unlink", expected=403)
        call("dad", "POST", family + "/unlink")
        assert not call("dad", "GET", "users/profile").json().get("family_id")
        respond("accept", invite())
        call("dad", "GET", file, expected=403)
        call("mom", "POST", family + "/unlink")
        assert call("mom", "GET", pregnancy).json()["profile"]["expected_due_date"] == due
        print("PASS unlink both roles, relink without inherited consent, Mom history retained")
    finally:
        cleanup()
        api.close()


if __name__ == "__main__" and sys.argv[1:] == ["--synthetic"]:
    try:
        run()
    except Exception as exc:
        print("FAILED", type(exc).__name__, str(exc) if isinstance(exc, AssertionError) else "",
              [(f.name, f.lineno) for f in traceback.extract_tb(exc.__traceback__)[-6:]])
        sys.exit(1)
