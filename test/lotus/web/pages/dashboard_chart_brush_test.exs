defmodule Lotus.Web.Pages.DashboardChartBrushTest do
  use Lotus.Web.Case

  import Phoenix.LiveViewTest

  setup do
    dashboard = public_dashboard_fixture(%{name: "Orders"})

    query =
      query_fixture(%{
        name: "Orders by day",
        statement:
          "SELECT CAST(CAST({{range_start}} AS text) AS date) AS day, 1 AS orders " <>
            "UNION ALL SELECT CAST(CAST({{range_end}} AS text) AS date), 2"
      })

    chart =
      query_card_fixture(dashboard, query, %{
        title: "Orders",
        visualization_config: %{"chart_type" => "line", "x_field" => "day", "y_field" => "orders"}
      })

    {:ok, period} =
      Lotus.create_dashboard_filter(dashboard, %{
        name: "period",
        label: "Period",
        filter_type: :date_range,
        widget: :date_range_picker,
        default_value: "last_30_days",
        position: 0
      })

    for {variable, type} <- [{"range_start", "date_range_start"}, {"range_end", "date_range_end"}] do
      {:ok, _} =
        Lotus.create_filter_mapping(chart, period, variable, transform: %{type: type})
    end

    {:ok, dashboard: dashboard, chart: chart}
  end

  test "a drag across a chart over time sets its date range filter", %{
    dashboard: dashboard,
    chart: chart
  } do
    {:ok, live, _html} = live(build_conn(), "/lotus/dashboards/#{dashboard.id}")
    html = render_async(live)

    # Its chart brushes to select, and hovers with the dashboard's others.
    assert html =~ ~s(&quot;brush&quot;:&quot;select&quot;)
    assert has_element?(live, ~s(#chart-#{chart.id}[data-fude-link="lotus-dashboard"]))

    live
    |> element("#chart-#{chart.id}")
    |> render_hook("fude:brush", %{
      "id" => "chart-#{chart.id}",
      "from" => "2026-03-01",
      "to" => "2026-03-31"
    })

    # The card runs with the range: its chart is of those days, and its
    # query's link has them.
    assert render_async(live) =~ "Day: from 2026-03-01 to 2026-03-31"
    assert has_element?(live, ~s(#card-#{chart.id}-menu-items a[href*="2026-03-31"]))
  end

  test "a public dashboard sets it too; a range that is not of dates sets nothing", %{
    dashboard: dashboard,
    chart: chart
  } do
    {:ok, live, _html} = live(build_conn(), "/lotus/public/#{dashboard.public_token}")
    render_async(live)

    chart_el = element(live, "#chart-#{chart.id}")
    render_hook(chart_el, "fude:brush", %{"id" => "chart-#{chart.id}", "from" => 1, "to" => 5})
    refute render_async(live) =~ "Day: from 2026-03-01 to 2026-03-31"

    render_hook(chart_el, "fude:brush", %{
      "id" => "chart-#{chart.id}",
      "from" => "2026-03-01",
      "to" => "2026-03-31"
    })

    assert render_async(live) =~ "Day: from 2026-03-01 to 2026-03-31"
  end

  test "a card that reads no date range zooms only if asked", %{dashboard: dashboard} do
    query = query_fixture(%{statement: "SELECT DATE '2026-03-01' AS day, 1 AS orders"})

    config = %{"chart_type" => "line", "x_field" => "day", "y_field" => "orders"}
    plain = query_card_fixture(dashboard, query, %{visualization_config: config, position: 1})

    zoomed =
      query_card_fixture(dashboard, query, %{
        visualization_config: Map.put(config, "zoom", "true"),
        position: 2
      })

    {:ok, live, _html} = live(build_conn(), "/lotus/dashboards/#{dashboard.id}")
    render_async(live)

    brush = fn card ->
      live
      |> element("#chart-#{card.id}")
      |> render()
      |> then(&Regex.run(~r/&quot;brush&quot;:&quot;(\w+)&quot;/, &1, capture: :all_but_first))
    end

    assert brush.(plain) in [nil, ["false"]]
    assert brush.(zoomed) == ["zoom"]
  end
end
