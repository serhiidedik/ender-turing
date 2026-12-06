import { redirect } from "@tanstack/react-router"
import { toast } from "sonner"

import { type Permission, UsersService } from "@/client"

export const hasPermission = (
  user: { permissions: Array<Permission> } | null | undefined,
  permission: Permission,
) => user?.permissions.includes(permission) ?? false

// beforeLoad guard: checks a fresh /users/me so a stale cache cannot grant access
export const requirePermission = async (permission: Permission) => {
  const { data: user } = await UsersService.readUserMe()
  if (!hasPermission(user, permission)) {
    toast.error("You don't have access to that page")
    throw redirect({ to: "/" })
  }
}
