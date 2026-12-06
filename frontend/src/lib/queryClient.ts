import {
  MutationCache,
  type Query,
  QueryCache,
  QueryClient,
} from "@tanstack/react-query"
import { AxiosError } from "axios"
import { toast } from "sonner"

const logout = () => {
  localStorage.removeItem("access_token")
  window.location.href = "/login"
}

const handleApiError = (error: Error, query?: Query<unknown, unknown>) => {
  if (!(error instanceof AxiosError)) return
  const status = error.response?.status
  const isCurrentUserQuery = query?.queryKey[0] === "currentUser"
  if (status === 401 || (status === 403 && isCurrentUserQuery)) {
    // the session is no longer valid (bad/expired token, deleted or deactivated
    // user); a 403 from /users/me itself cannot be repaired by refetching it
    logout()
  } else if (status === 403) {
    // authenticated but not permitted: keep the session, refresh the permissions
    toast.error("You don't have permission to do that", { id: "forbidden" })
    queryClient.invalidateQueries({ queryKey: ["currentUser"] })
  }
}

export const queryClient: QueryClient = new QueryClient({
  queryCache: new QueryCache({
    onError: (error, query) => handleApiError(error, query),
  }),
  mutationCache: new MutationCache({
    onError: (error) => handleApiError(error),
  }),
})
