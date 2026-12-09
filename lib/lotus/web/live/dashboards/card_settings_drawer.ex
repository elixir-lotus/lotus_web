defmodule Lotus.Web.Dashboards.CardSettingsDrawer do
  @moduledoc """
  Drawer component for configuring individual dashboard cards.
  Slides in from the right side.
  """

  use Lotus.Web, :live_component

  alias Lotus.Web.Charts
  alias Lotus.Web.Dashboards.FilterConnections
  alias Lotus.Web.Dashboards.LiveCards
  alias Lotus.Web.Queries.ChartFields
  alias Lotus.Web.Queries.ChartOptions

  @impl Phoenix.LiveComponent
  def mount(socket) do
    {:ok,
     assign(socket,
       visible: false,
       card: nil,
       filters: [],
       available_columns: []
     )}
  end

  @impl Phoenix.LiveComponent
  def render(assigns) do
    ~H"""
    <div
      class={[
        "fixed sm:absolute top-0 right-0 h-full w-full sm:w-80 bg-white dark:bg-gray-800 border-l border-gray-200 dark:border-gray-700 z-20 transition-transform duration-300 ease-in-out overflow-hidden",
        if(@visible, do: "translate-x-0", else: "translate-x-full")
      ]}
      inert={!@visible}
    >
      <%= if @visible && @card do %>
        <div class="h-full flex flex-col">
          <.header card={@card} parent={@parent} />
          <div class="flex-1 overflow-y-auto p-4 space-y-6">
            <.title_section card={@card} parent={@parent} />
            <.layout_section card={@card} parent={@parent} />

            <%= if @card.card_type == :query do %>
              <.query_section card={@card} />
              <.visualization_section card={@card} columns={@available_columns} parent={@parent} />
              <.filter_mapping_section card={@card} filters={@filters} parent={@parent} />
            <% else %>
              <.content_section :if={@card.card_type != :pro} card={@card} filters={@filters} parent={@parent} />
            <% end %>

            <.danger_section card={@card} parent={@parent} />
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp header(assigns) do
    ~H"""
    <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-700/50 flex items-center justify-between">
      <h3 class="font-medium text-gray-900 dark:text-white">
        <%= gettext("Card Settings") %>
      </h3>
      <button
        phx-click="close_card_settings"
        phx-target={@parent}
        class="p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
      >
        <Icons.x_mark class="h-5 w-5" />
      </button>
    </div>
    """
  end

  defp title_section(assigns) do
    ~H"""
    <div>
      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
        <%= gettext("Card Title") %>
      </label>
      <form id="card-title-form" phx-change="update_card_title" phx-target={@parent}>
        <input type="hidden" name="card_id" value={@card.id} />
        <input
          type="text"
          name="title"
          value={@card.title || ""}
          phx-debounce="150"
          placeholder={default_title(@card)}
          class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2.5 bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
        />
      </form>
    </div>
    """
  end

  defp query_section(assigns) do
    ~H"""
    <div>
      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
        <%= gettext("Query") %>
      </label>
      <%= if @card.query do %>
        <div class="flex items-center justify-between p-2.5 bg-gray-50 dark:bg-gray-700/50 rounded-lg border border-gray-200 dark:border-gray-600">
          <span class="text-sm text-gray-900 dark:text-white truncate">
            <%= @card.query.name %>
          </span>
          <.link
            navigate={lotus_path(["queries", @card.query.id])}
            class="ml-2 shrink-0 text-sm text-pink-600 hover:text-pink-700 dark:text-pink-400 dark:hover:text-pink-300"
          >
            <%= gettext("Edit") %>
          </.link>
        </div>
      <% else %>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          <%= gettext("No query assigned") %>
        </p>
      <% end %>
    </div>
    """
  end

  # Where a card goes and how big it is: on the dashboard itself.
  defp layout_section(assigns) do
    ~H"""
    <p class="text-xs text-gray-500 dark:text-gray-400">
      <%= gettext("Drag the card by its title to move it, and by its corner to resize it; or, with the card focused, Alt and the arrow keys (with Shift to resize). Its chevron sets whether it starts folded.") %>
    </p>
    """
  end

  defp visualization_section(assigns) do
    config = stringify_config(assigns.card.visualization_config || %{})

    assigns =
      assign(assigns,
        config: config,
        chart_type: config["chart_type"],
        x_field: config["x_field"],
        y_field: config["y_field"],
        series_field: config["series_field"],
        value_field: config["value_field"],
        kpi_label: config["kpi_label"] || "",
        bin_count: config["bin_count"] || "10",
        size_field: config["size_field"],
        min_value: config["min_value"] || "0",
        max_value: config["max_value"] || "100",
        goal_value: config["goal_value"] || "100",
        comparison_field: config["comparison_field"],
        spark_field: config["spark_field"],
        y2_field: config["y2_field"],
        y2_axis_title: config["y2_axis_title"] || ""
      )

    ~H"""
    <div>
      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
        <%= gettext("Visualization") %>
      </label>
      <form id="card-visualization-form" phx-change="update_card_visualization" phx-target={@parent}>
        <input type="hidden" name="card_id" value={@card.id} />

        <div class="space-y-3">
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
              <%= gettext("Chart Type") %>
            </label>
            <select
              name="visualization[chart_type]"
              class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
            >
              <option value=""><%= gettext("Table (default)") %></option>
              <option :for={type <- Charts.chart_type_ids()} value={type} selected={@chart_type == type}>
                <%= chart_type_label(type) %>
              </option>
            </select>
          </div>

          <%= if @chart_type in ~w(kpi gauge progress trend) do %>
            <div>
              <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                <%= gettext("Value Field") %>
              </label>
              <select
                name="visualization[value_field]"
                class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
              >
                <option value=""><%= gettext("Select field...") %></option>
                <%= for col <- @columns do %>
                  <option value={col} selected={@value_field == col}><%= col %></option>
                <% end %>
              </select>
            </div>
            <div>
              <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                <%= gettext("Label") %> <span class="text-gray-400">(<%= gettext("optional") %>)</span>
              </label>
              <input
                type="text"
                name="visualization[kpi_label]"
                value={@kpi_label}
                placeholder={gettext("e.g. Total Orders")}
                class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
              />
            </div>
            <div :if={@chart_type in ~w(kpi trend)}>
              <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                <%= gettext("History") %> <span class="text-gray-400">(<%= gettext("optional") %>)</span>
              </label>
              <select
                name="visualization[spark_field]"
                class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
              >
                <option value=""><%= gettext("None") %></option>
                <%= for col <- @columns do %>
                  <option value={col} selected={@spark_field == col}><%= col %></option>
                <% end %>
              </select>
            </div>
            <%= if @chart_type == "gauge" do %>
              <div class="grid grid-cols-2 gap-2">
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1"><%= gettext("Min") %></label>
                  <input type="number" name="visualization[min_value]" value={@min_value}
                    class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500" />
                </div>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1"><%= gettext("Max") %></label>
                  <input type="number" name="visualization[max_value]" value={@max_value}
                    class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500" />
                </div>
              </div>
            <% end %>
            <%= if @chart_type == "progress" do %>
              <div>
                <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1"><%= gettext("Goal Value") %></label>
                <input type="number" name="visualization[goal_value]" value={@goal_value}
                  class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500" />
              </div>
            <% end %>
            <%= if @chart_type == "trend" do %>
              <div>
                <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                  <%= gettext("Comparison Field") %> <span class="text-gray-400">(<%= gettext("optional") %>)</span>
                </label>
                <select
                  name="visualization[comparison_field]"
                  class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                >
                  <option value=""><%= gettext("Use previous row") %></option>
                  <%= for col <- @columns do %>
                    <option value={col} selected={@comparison_field == col}><%= col %></option>
                  <% end %>
                </select>
              </div>
            <% end %>
          <% else %>
            <%= if Charts.slots(@chart_type) != [] do %>
              <ChartFields.fields
                type={@chart_type}
                config={@config}
                columns={@columns}
                prefix="visualization"
                label_class="block text-xs text-gray-500 dark:text-gray-400 mb-1"
                input_class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
              />
            <% end %>
            <%= if @chart_type && Charts.slots(@chart_type) == [] do %>
              <div :if={@chart_type in ~w(map bubble_map)}>
                <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                  <%= gettext("Map") %>
                </label>
                <select
                  name="visualization[map]"
                  class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                >
                  <option value="world" selected={@config["map"] != "us-states"}><%= gettext("World (countries)") %></option>
                  <option value="us-states" selected={@config["map"] == "us-states"}><%= gettext("United States (states)") %></option>
                </select>
              </div>
              <div>
                <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                  <%= x_field_label(@chart_type) %>
                </label>
                <select
                  name="visualization[x_field]"
                  class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                >
                  <option value=""><%= gettext("Select field...") %></option>
                  <%= for col <- @columns do %>
                    <option value={col} selected={@x_field == col}><%= col %></option>
                  <% end %>
                </select>
              </div>

              <%= if @chart_type not in ~w(histogram sparkline) do %>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                    <%= y_field_label(@chart_type) %>
                  </label>
                  <select
                    name="visualization[y_field]"
                    class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                  >
                    <option value=""><%= gettext("Select field...") %></option>
                    <%= for col <- @columns do %>
                      <option value={col} selected={@y_field == col}><%= col %></option>
                    <% end %>
                  </select>
                </div>
              <% end %>

              <%= if @chart_type == "combo" do %>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                    <%= gettext("Line Series") %> <span class="text-gray-400">(<%= gettext("optional") %>)</span>
                  </label>
                  <select
                    name="visualization[y2_field]"
                    class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                  >
                    <option value=""><%= gettext("None") %></option>
                    <%= for col <- @columns do %>
                      <option value={col} selected={@y2_field == col}><%= col %></option>
                    <% end %>
                  </select>
                </div>
              <% end %>

              <%= if @chart_type == "histogram" do %>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                    <%= gettext("Number of Bins") %>
                  </label>
                  <input
                    type="number"
                    name="visualization[bin_count]"
                    value={@bin_count}
                    min="2"
                    max="100"
                    class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                  />
                </div>
              <% end %>

              <%= if @chart_type == "bubble" do %>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                    <%= gettext("Size Field") %> <span class="text-gray-400">(<%= gettext("optional") %>)</span>
                  </label>
                  <select
                    name="visualization[size_field]"
                    class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                  >
                    <option value=""><%= gettext("None") %></option>
                    <%= for col <- @columns do %>
                      <option value={col} selected={@size_field == col}><%= col %></option>
                    <% end %>
                  </select>
                </div>
              <% end %>

              <div :if={@chart_type != "map"}>
                <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                  <%= gettext("Color/Series Field") %> <span class="text-gray-400">(<%= gettext("optional") %>)</span>
                </label>
                <select
                  name="visualization[series_field]"
                  class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
                >
                  <option value=""><%= gettext("None") %></option>
                  <%= for col <- @columns do %>
                    <option value={col} selected={@series_field == col}><%= col %></option>
                  <% end %>
                </select>
              </div>
            <% end %>
          <% end %>
          <ChartOptions.options :if={@chart_type} config={@config} columns={@columns} prefix="visualization" />
          <.live_section :if={LiveCards.kind?(@card)} card={@card} config={@config} />
        </div>
      </form>
    </div>
    """
  end

  # A line, area or scatter chart can be live: it takes its new rows every
  # few seconds, when its query reads `{{since}}`.
  attr(:card, :map, required: true)
  attr(:config, :map, required: true)

  defp live_section(assigns) do
    assigns =
      assign(assigns,
        reads_since?: LiveCards.reads_since?(assigns.card),
        on?: assigns.config["live"] in [true, "true"],
        window: Integer.to_string(LiveCards.window(assigns.card)),
        seconds: LiveCards.tick_seconds(),
        variable: LiveCards.variable()
      )

    ~H"""
    <section id="card-live-settings" class="pt-4 space-y-3 border-t border-gray-200 dark:border-gray-600">
      <h4 class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wide">
        <%= gettext("Live") %>
      </h4>
      <div class="flex items-center justify-between">
        <label for="card-live-toggle" class="text-sm text-gray-700 dark:text-gray-300">
          <%= gettext("Add new rows as they come") %>
        </label>
        <label class={["relative inline-flex items-center", if(@reads_since?, do: "cursor-pointer", else: "cursor-not-allowed opacity-50")]}>
          <input type="hidden" name="visualization[live]" value="false" />
          <input
            type="checkbox"
            id="card-live-toggle"
            name="visualization[live]"
            value="true"
            checked={@on? and @reads_since?}
            disabled={not @reads_since?}
            class="sr-only peer"
          />
          <div class="w-9 h-5 bg-gray-200 peer-focus:outline-none peer-focus:ring-2 peer-focus:ring-pink-300 dark:peer-focus:ring-pink-800 rounded-full peer dark:bg-gray-600 peer-checked:after:translate-x-full rtl:peer-checked:after:-translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-4 after:w-4 after:transition-all dark:border-gray-500 peer-checked:bg-pink-500">
          </div>
        </label>
      </div>
      <%= if @reads_since? do %>
        <div :if={@on?}>
          <label for="card-live-window" class="block text-xs text-gray-500 dark:text-gray-400 mb-1">
            <%= gettext("Points kept") %>
          </label>
          <select
            id="card-live-window"
            name="visualization[live_window]"
            class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
          >
            <option :for={n <- LiveCards.windows()} value={n} selected={@window == Integer.to_string(n)}>
              <%= gettext("Last %{count}", count: n) %>
            </option>
          </select>
        </div>
        <p class="text-xs text-gray-500 dark:text-gray-400">
          <%= gettext("Every %{seconds} seconds, the query runs with {{%{variable}}} set to the last value of the x axis, and its new rows join the chart.",
            seconds: @seconds,
            variable: @variable
          ) %>
        </p>
      <% else %>
        <p class="text-xs text-gray-500 dark:text-gray-400">
          <%= gettext("To make this chart live, filter its query on the x axis with a {{%{variable}}} variable, for example %{example}.",
            variable: @variable,
            example: "[[WHERE created_at > {{since}}]]"
          ) %>
        </p>
      <% end %>
    </section>
    """
  end

  defp filter_mapping_section(assigns) do
    ~H"""
    <div>
      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
        <%= gettext("Filter Mappings") %>
      </label>
      <%= if @filters == [] do %>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          <%= gettext("No dashboard filters configured.") %>
        </p>
      <% else %>
        <div class="space-y-2">
          <%= for filter <- @filters do %>
            <.filter_mapping_row filter={filter} card={@card} parent={@parent} />
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp filter_mapping_row(assigns) do
    query = assigns.card.query
    variables = if query, do: query.variables || [], else: []
    entries = FilterConnections.entries(assigns.card.filter_mappings, assigns.filter)

    assigns =
      assign(assigns,
        variables: variables,
        current_mapping: Enum.find_value(entries, & &1.variable_name),
        entries: entries,
        split: Enum.any?(entries, & &1.transform)
      )

    ~H"""
    <div id={"filter-mapping-#{@filter.name}"} class="p-2 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
    <form
      id={"filter-mapping-form-#{@filter.name}"}
      phx-change="update_filter_mapping"
      phx-target={@parent}
      class="flex items-center gap-2"
    >
      <input type="hidden" name="card-id" value={@card.id} />
      <input type="hidden" name="filter-name" value={@filter.name} />
      <span class="text-sm text-gray-700 dark:text-gray-300 min-w-[80px]">
        <%= @filter.label || @filter.name %>
      </span>
      <Icons.chevron_right class="h-4 w-4 text-gray-400" />
      <select
        name={"filter_mapping[#{@filter.name}]"}
        class="flex-1 border border-gray-300 dark:border-gray-600 rounded p-1.5 text-sm bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
      >
        <option value=""><%= gettext("Not mapped") %></option>
        <%= for var <- @variables do %>
          <option value={var.name} selected={@current_mapping == var.name}>
            <%= var.label || var.name %>
          </option>
        <% end %>
      </select>
    </form>
    <p :if={@split} class="mt-1.5 text-xs text-gray-500 dark:text-gray-400">
      <%= gettext("Split into %{variables}. A new choice replaces the split.",
        variables: split_description(@entries)
      ) %>
    </p>
    </div>
    """
  end

  defp content_section(assigns) do
    content_value = get_content_value(assigns.card)
    assigns = assign(assigns, :content_value, content_value)

    ~H"""
    <div>
      <label
        id={"card-content-label-#{@card.id}"}
        class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
      >
        <%= content_label(@card.card_type) %>
      </label>
      <%!-- A text is written in the card itself, in edit mode. --%>
      <div :if={@card.card_type == :text} class="space-y-2 text-xs text-gray-500 dark:text-gray-400">
        <p><%= gettext("Write the text in the card itself: # for a heading, and the toolbar for the rest. A card with no title and one heading is a heading over the cards under it.") %></p>
        <p :if={@filters != []}>
          <%= gettext("A filter's value goes in with its name in braces:") %>
          <code :for={filter <- @filters} class="mr-1 rounded bg-gray-100 px-1 py-0.5 text-gray-700 dark:bg-gray-700 dark:text-gray-200">{"{{#{filter.name}}}"}</code>
        </p>
      </div>
      <form
        :if={@card.card_type == :link}
        id="card-content-form"
        phx-change="update_card_content"
        phx-target={@parent}
      >
        <input type="hidden" name="card_id" value={@card.id} />
        <input type="hidden" name="card_type" value={@card.card_type} />
        <input
          type="url"
          name="content"
          value={@content_value}
          phx-debounce="150"
          placeholder="https://example.com"
          class="w-full border border-gray-300 dark:border-gray-600 rounded-lg p-2.5 bg-white dark:bg-gray-700 dark:text-white focus:ring-pink-500 focus:border-pink-500"
        />
      </form>
    </div>
    """
  end

  defp get_content_value(%{card_type: :link, content: content}) do
    case content do
      nil -> ""
      url when is_binary(url) -> url
      %{"url" => url} -> url || ""
      %{url: url} -> url || ""
      _ -> ""
    end
  end

  defp get_content_value(%{card_type: type, content: content}) when type in [:text, :heading] do
    case content do
      nil -> ""
      text when is_binary(text) -> text
      %{"text" => text} -> text || ""
      %{text: text} -> text || ""
      _ -> ""
    end
  end

  defp get_content_value(_), do: ""

  defp content_label(:text), do: gettext("Text Content")
  defp content_label(:heading), do: gettext("Heading Text")
  defp content_label(:link), do: gettext("Link URL")
  defp content_label(_), do: gettext("Content")

  defp danger_section(assigns) do
    ~H"""
    <div class="pt-4 border-t border-gray-200 dark:border-gray-700">
      <button
        phx-click="delete_card"
        phx-value-card-id={@card.id}
        phx-target={@parent}
        data-confirm={gettext("Are you sure you want to delete this card?")}
        class="w-full flex items-center justify-center gap-2 px-4 py-2 text-sm font-medium text-red-600 dark:text-red-400 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg hover:bg-red-100 dark:hover:bg-red-900/30 transition-colors"
      >
        <Icons.trash class="h-4 w-4" />
        <%= gettext("Delete Card") %>
      </button>
    </div>
    """
  end

  defp split_description(entries) do
    Enum.map_join(entries, ", ", fn entry ->
      "#{entry.variable_name} (#{transform_label(entry.transform)})"
    end)
  end

  defp transform_label(%{"type" => type}), do: transform_label(type)
  defp transform_label(%{type: type}), do: transform_label(type)
  defp transform_label("date_range_start"), do: gettext("range start")
  defp transform_label("date_range_end"), do: gettext("range end")
  defp transform_label(_transform), do: gettext("whole value")

  defp default_title(%{card_type: :query, query: query}) when not is_nil(query) do
    query.name || gettext("Query")
  end

  defp default_title(%{card_type: :query}), do: gettext("Query")
  defp default_title(%{card_type: :text}), do: gettext("Text")
  defp default_title(%{card_type: :heading}), do: gettext("Heading")
  defp default_title(%{card_type: :link}), do: gettext("Link")
  defp default_title(%{card_type: :pro}), do: gettext("Lotus Pro")
  defp default_title(_), do: gettext("Card")

  defp stringify_config(config) when is_map(config) do
    Map.new(config, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp chart_type_label(type), do: Charts.chart_type_label(type)

  defp x_field_label("histogram"), do: gettext("Data Field")
  defp x_field_label(type) when type in ~w(map bubble_map), do: gettext("Region Field")
  defp x_field_label(_type), do: gettext("X-Axis Field")

  defp y_field_label("combo"), do: gettext("Bar Series (Y-Axis)")
  defp y_field_label(type) when type in ~w(map bubble_map), do: gettext("Value Field")
  defp y_field_label(_type), do: gettext("Y-Axis Field")

  @impl Phoenix.LiveComponent
  def update(params, socket) do
    {:ok, assign(socket, params)}
  end
end
