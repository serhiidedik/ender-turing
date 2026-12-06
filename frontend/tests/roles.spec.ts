import { expect, test } from "@playwright/test"
import { LoginService, UsersService } from "../src/client"
import { client } from "../src/client/client.gen"
import { firstSuperuser, firstSuperuserPassword } from "./config.ts"
import { createUser } from "./utils/privateApi"
import { randomEmail, randomPassword } from "./utils/random"
import { logInUser } from "./utils/user"

test.use({ storageState: { cookies: [], origins: [] } })

// privateApi.ts points the shared client at VITE_API_URL; the admin token is
// needed to create a manager, which the private API cannot do
const createManager = async (email: string, password: string) => {
  const token = (
    await LoginService.loginAccessToken({
      body: { username: firstSuperuser, password: firstSuperuserPassword },
    })
  ).data.access_token
  client.setConfig({ auth: () => token })
  await UsersService.createUser({
    body: { email, password, role: "manager", is_active: true },
  })
}

test.describe("Manager", () => {
  test("sees users read-only and the metrics page", async ({ page }) => {
    const email = randomEmail()
    const password = randomPassword()
    await createManager(email, password)
    await logInUser(page, email, password)

    await page.goto("/admin")
    await expect(page.getByRole("heading", { name: "Users" })).toBeVisible()
    await expect(page.getByRole("row").filter({ hasText: email })).toBeVisible()
    await expect(page.getByRole("button", { name: "Add User" })).toHaveCount(0)
    await expect(page.getByRole("button", { name: "Actions" })).toHaveCount(0)

    await page.goto("/metrics")
    await expect(page.getByRole("heading", { name: "Metrics" })).toBeVisible()
    await expect(page.getByTestId("metric-total_users")).toBeVisible()
  })
})

test.describe("Member", () => {
  test("is redirected to / from /admin and /metrics", async ({ page }) => {
    const email = randomEmail()
    const password = randomPassword()
    await createUser({ email, password })
    await logInUser(page, email, password)

    await page.goto("/admin")
    await expect(page).toHaveURL("/")
    await expect(
      page.getByText("You don't have access to that page"),
    ).toBeVisible()

    await page.goto("/metrics")
    await expect(page).toHaveURL("/")
    await expect(page.getByRole("link", { name: "Metrics" })).toHaveCount(0)
    await expect(page.getByRole("link", { name: "Admin" })).toHaveCount(0)
  })
})
