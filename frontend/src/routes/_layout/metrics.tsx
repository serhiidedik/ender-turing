import { useSuspenseQuery } from "@tanstack/react-query"
import { createFileRoute } from "@tanstack/react-router"
import { Suspense } from "react"

import { MetricsService } from "@/client"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { requirePermission } from "@/lib/permissions"

export const Route = createFileRoute("/_layout/metrics")({
  component: Metrics,
  beforeLoad: () => requirePermission("metrics:read"),
  head: () => ({
    meta: [
      {
        title: "Metrics - FastAPI Template",
      },
    ],
  }),
})

const labels = [
  ["total_users", "Total users"],
  ["active_users", "Active users"],
  ["admins", "Admins"],
  ["managers", "Managers"],
  ["members", "Members"],
  ["total_items", "Total items"],
] as const

function MetricsContent() {
  const { data } = useSuspenseQuery({
    queryKey: ["metrics"],
    queryFn: async () => (await MetricsService.readMetrics()).data,
  })

  return (
    <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
      {labels.map(([key, label]) => (
        <Card key={key}>
          <CardHeader>
            <CardTitle className="text-sm font-medium">{label}</CardTitle>
          </CardHeader>
          <CardContent>
            <p className="text-2xl font-bold" data-testid={`metric-${key}`}>
              {data[key]}
            </p>
          </CardContent>
        </Card>
      ))}
    </div>
  )
}

function Metrics() {
  return (
    <div className="flex flex-col gap-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Metrics</h1>
        <p className="text-muted-foreground">Overview of users and items</p>
      </div>
      <Suspense fallback={<p className="text-muted-foreground">Loading...</p>}>
        <MetricsContent />
      </Suspense>
    </div>
  )
}
