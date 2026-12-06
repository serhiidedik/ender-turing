import { redirect } from "@tanstack/react-router"
import { AxiosError } from "axios"
import { toast } from "sonner"

import { type Permission, type UserMePublic, UsersService } from "@/client"
import { queryClient } from "@/lib/queryClient"

export const hasPermission = (
  user: { permissions: Array<Permission> } | null | undefined,
  permission: Permission,
) => user?.permissions.includes(permission) ?? false

// beforeLoad guard: fetches a fresh /users/me through the shared ["currentUser"]
// cache, so the sidebar and pages see the same permissions the guard used
export const requirePermission = async (permission: Permission) => {
  let user: UserMePublic
  try {
    user = await queryClient.fetchQuery({
      queryKey: ["currentUser"],
      queryFn: async () => (await UsersService.readUserMe()).data,
      staleTime: 0,
    })
  } catch (error) {
    if (error instanceof AxiosError && error.response?.status === 401) {
      localStorage.removeItem("access_token")
      throw redirect({ to: "/login" })
    }
    throw error
  }
  if (!hasPermission(user, permission)) {
    toast.error("You don't have access to that page")
    throw redirect({ to: "/" })
  }
}
