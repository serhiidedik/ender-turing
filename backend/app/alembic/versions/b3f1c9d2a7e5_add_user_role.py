"""Add user role, replacing is_superuser

Upgrade: superusers become 'admin', everyone else 'member'; is_active is not
touched. Downgrade: admins get is_superuser back; managers fall back to regular
users (is_superuser = false) because the old schema has no manager role.

Revision ID: b3f1c9d2a7e5
Revises: fe56fa70289e
Create Date: 2026-12-06 12:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = 'b3f1c9d2a7e5'
down_revision = 'fe56fa70289e'
branch_labels = None
depends_on = None


def upgrade():
    op.add_column(
        'user',
        sa.Column(
            'role', sa.String(length=16), nullable=False, server_default='member'
        ),
    )
    op.create_check_constraint(
        'ck_user_role', 'user', "role IN ('admin', 'manager', 'member')"
    )
    op.execute('UPDATE "user" SET role = \'admin\' WHERE is_superuser')
    op.drop_column('user', 'is_superuser')


def downgrade():
    op.add_column(
        'user',
        sa.Column(
            'is_superuser', sa.Boolean(), nullable=False, server_default=sa.false()
        ),
    )
    op.execute('UPDATE "user" SET is_superuser = true WHERE role = \'admin\'')
    # The original column had no server default; the one above only backfilled rows.
    op.alter_column('user', 'is_superuser', server_default=None)
    op.drop_constraint('ck_user_role', 'user', type_='check')
    op.drop_column('user', 'role')
