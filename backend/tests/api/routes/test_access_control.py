from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlmodel import Session

from app.core.config import settings
from app.core.permissions import UserRole
from tests.utils.item import create_random_item
from tests.utils.user import create_random_user, create_user_with_role
from tests.utils.utils import random_email, random_lower_string

API = settings.API_V1_STR
ADMIN, MANAGER, MEMBER = UserRole.ADMIN, UserRole.MANAGER, UserRole.MEMBER

# endpoint -> (method, path, roles allowed); {other} is another user's id
ENDPOINTS: dict[str, tuple[str, str, set[UserRole]]] = {
    "list_users": ("GET", "/users/", {ADMIN, MANAGER}),
    "read_other_user": ("GET", "/users/{other}", {ADMIN, MANAGER}),
    "create_user": ("POST", "/users/", {ADMIN}),
    "update_other_user": ("PATCH", "/users/{other}", {ADMIN}),
    "delete_other_user": ("DELETE", "/users/{other}", {ADMIN}),
    "read_metrics": ("GET", "/metrics/", {ADMIN, MANAGER}),
    "read_other_item": ("GET", "/items/{item}", {ADMIN}),
    "update_other_item": ("PUT", "/items/{item}", {ADMIN}),
    "delete_other_item": ("DELETE", "/items/{item}", {ADMIN}),
    "password_recovery_html": (
        "POST",
        "/password-recovery-html-content/{other_email}",
        {ADMIN},
    ),
}


@pytest.mark.parametrize("role", list(UserRole))
@pytest.mark.parametrize("endpoint", list(ENDPOINTS))
def test_role_endpoint_matrix(
    client: TestClient, db: Session, role: UserRole, endpoint: str
) -> None:
    method, path, allowed = ENDPOINTS[endpoint]
    _, headers = create_user_with_role(client=client, db=db, role=role)
    other = create_random_user(db)
    item = create_random_item(db)
    body: dict[str, Any] | None = None
    if endpoint == "create_user":
        body = {"email": random_email(), "password": random_lower_string()}
    elif endpoint == "update_other_user":
        body = {"full_name": "Changed Name"}
    elif endpoint == "update_other_item":
        body = {"title": "Changed Title"}

    url = path.format(other=other.id, item=item.id, other_email=other.email)
    r = client.request(method, f"{API}{url}", headers=headers, json=body)

    assert r.status_code == (200 if role in allowed else 403), r.text


@pytest.mark.parametrize(
    ("role", "permissions"),
    [
        (ADMIN, ["items:manage_all", "metrics:read", "users:manage", "users:read"]),
        (MANAGER, ["metrics:read", "users:read"]),
        (MEMBER, []),
    ],
)
def test_every_role_reads_and_updates_own_profile(
    client: TestClient, db: Session, role: UserRole, permissions: list[str]
) -> None:
    _, headers = create_user_with_role(client=client, db=db, role=role)

    r = client.get(f"{API}/users/me", headers=headers)
    assert r.status_code == 200
    assert r.json().get("role") == role
    assert r.json().get("permissions") == permissions

    r = client.patch(f"{API}/users/me", headers=headers, json={"full_name": "New"})
    assert r.status_code == 200
    assert r.json()["full_name"] == "New"


def test_demoted_user_loses_access_on_existing_token(
    client: TestClient, db: Session, superuser_token_headers: dict[str, str]
) -> None:
    manager, headers = create_user_with_role(client=client, db=db, role=MANAGER)
    assert client.get(f"{API}/users/", headers=headers).status_code == 200

    r = client.patch(
        f"{API}/users/{manager.id}",
        headers=superuser_token_headers,
        json={"role": "member"},
    )
    assert r.status_code == 200

    assert client.get(f"{API}/users/", headers=headers).status_code == 403


def test_deactivated_user_session_gets_401(
    client: TestClient, db: Session, superuser_token_headers: dict[str, str]
) -> None:
    user, headers = create_user_with_role(client=client, db=db, role=MEMBER)
    assert client.get(f"{API}/users/me", headers=headers).status_code == 200

    r = client.patch(
        f"{API}/users/{user.id}",
        headers=superuser_token_headers,
        json={"is_active": False},
    )
    assert r.status_code == 200

    r = client.get(f"{API}/users/me", headers=headers)
    assert r.status_code == 401
    assert r.json()["detail"] == "Inactive user"


def test_deleted_user_token_gets_401(
    client: TestClient, db: Session, superuser_token_headers: dict[str, str]
) -> None:
    user, headers = create_user_with_role(client=client, db=db, role=MEMBER)
    r = client.delete(f"{API}/users/{user.id}", headers=superuser_token_headers)
    assert r.status_code == 200

    assert client.get(f"{API}/users/me", headers=headers).status_code == 401


@pytest.mark.parametrize(
    "change", [{"role": "member"}, {"role": "manager"}, {"is_active": False}]
)
def test_admin_cannot_change_own_access(
    client: TestClient, db: Session, change: dict[str, Any]
) -> None:
    admin, headers = create_user_with_role(client=client, db=db, role=ADMIN)

    r = client.patch(f"{API}/users/{admin.id}", headers=headers, json=change)
    assert r.status_code == 403

    me = client.get(f"{API}/users/me", headers=headers).json()
    assert me.get("role") == "admin"
    assert me.get("is_active") is True


def test_admin_cannot_delete_self(client: TestClient, db: Session) -> None:
    admin, headers = create_user_with_role(client=client, db=db, role=ADMIN)

    assert client.delete(f"{API}/users/{admin.id}", headers=headers).status_code == 403
    assert client.delete(f"{API}/users/me", headers=headers).status_code == 403
    assert client.get(f"{API}/users/me", headers=headers).status_code == 200


def test_update_me_cannot_escalate(client: TestClient, db: Session) -> None:
    _, headers = create_user_with_role(client=client, db=db, role=MEMBER)

    r = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={"role": "admin", "is_active": False, "full_name": "Sneaky"},
    )
    assert r.status_code == 200

    me = client.get(f"{API}/users/me", headers=headers).json()
    assert me.get("role") == "member"
    assert me.get("is_active") is True
    assert me.get("permissions") == []
    assert client.get(f"{API}/users/", headers=headers).status_code == 403


def test_signup_ignores_role_and_creates_member(client: TestClient) -> None:
    r = client.post(
        f"{API}/users/signup",
        json={
            "email": random_email(),
            "password": random_lower_string(),
            "role": "admin",
            "is_active": False,
        },
    )
    assert r.status_code == 200
    assert r.json().get("role") == "member"
    assert r.json()["is_active"] is True


@pytest.mark.parametrize("field", ["role", "is_active", "email"])
def test_explicit_null_on_required_user_field_is_rejected(
    client: TestClient, db: Session, field: str
) -> None:
    _, admin_headers = create_user_with_role(client=client, db=db, role=ADMIN)
    other = create_random_user(db)
    r = client.patch(
        f"{API}/users/{other.id}", headers=admin_headers, json={field: None}
    )
    assert r.status_code == 422, r.text


def test_explicit_null_email_on_own_profile_is_rejected(
    client: TestClient, db: Session
) -> None:
    _, headers = create_user_with_role(client=client, db=db, role=MEMBER)
    r = client.patch(f"{API}/users/me", headers=headers, json={"email": None})
    assert r.status_code == 422, r.text


def test_invalid_token_gets_401(client: TestClient) -> None:
    r = client.get(f"{API}/users/me", headers={"Authorization": "Bearer invalid"})
    assert r.status_code == 401
    assert r.headers["WWW-Authenticate"] == "Bearer"
