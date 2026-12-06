"""Create a demo manager and a demo member for trying the three access levels locally.

Development only (FASTAPI_ENV=development, like the private API). Idempotent. The demo
users share FIRST_SUPERUSER_PASSWORD, so no new secret is introduced; the admin is the
existing FIRST_SUPERUSER.

    docker compose exec backend python -m app.seed_demo_users
"""

import logging

from sqlmodel import Session

from app import crud
from app.core.config import settings
from app.core.db import engine
from app.core.permissions import UserRole
from app.models import UserCreate

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

DEMO_USERS = {
    "manager@example.com": UserRole.MANAGER,
    "member@example.com": UserRole.MEMBER,
}


def main() -> None:
    if settings.FASTAPI_ENV != "development":
        raise SystemExit("Refusing to seed demo users outside FASTAPI_ENV=development")
    with Session(engine) as session:
        for email, role in DEMO_USERS.items():
            if crud.get_user_by_email(session=session, email=email):
                logger.info("%s already exists", email)
                continue
            crud.create_user(
                session=session,
                user_create=UserCreate(
                    email=email,
                    password=settings.FIRST_SUPERUSER_PASSWORD,
                    role=role,
                    full_name=f"Demo {role.value}",
                ),
            )
            logger.info("Created %s (%s)", email, role.value)


if __name__ == "__main__":
    main()
