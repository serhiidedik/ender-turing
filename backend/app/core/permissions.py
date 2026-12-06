from enum import StrEnum
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from app.models import User


class UserRole(StrEnum):
    ADMIN = "admin"
    MANAGER = "manager"
    MEMBER = "member"


class Permission(StrEnum):
    USERS_READ = "users:read"
    USERS_MANAGE = "users:manage"
    METRICS_READ = "metrics:read"
    ITEMS_MANAGE_ALL = "items:manage_all"


# The single source of access rules: changing what a role may do is an edit here.
ROLE_PERMISSIONS: dict[UserRole, frozenset[Permission]] = {
    UserRole.ADMIN: frozenset(Permission),
    UserRole.MANAGER: frozenset({Permission.USERS_READ, Permission.METRICS_READ}),
    UserRole.MEMBER: frozenset(),
}


def permissions_for(role: UserRole) -> list[Permission]:
    return sorted(ROLE_PERMISSIONS.get(role, frozenset()))


def has_permission(user: User, permission: Permission) -> bool:
    return permission in ROLE_PERMISSIONS.get(user.role, frozenset())
