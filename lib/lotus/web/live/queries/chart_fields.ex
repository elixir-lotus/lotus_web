defmodule Lotus.Web.Queries.ChartFields do
  @moduledoc false
  # The fields of a chart type that `Lotus.Web.Charts.slots/1` lists: a
  # select of the result's columns for each, or a number. The query
  # editor's settings and a dashboard card's settings both draw them; the
  # inputs are named `name`, or `visualization[name]` with
  # `prefix="visualization"`.

  use Phoenix.Component
  use Gettext, backend: Lotus.Web.Gettext

  alias Lotus.Web.Charts

  attr(:type, :string, required: true)
  attr(:config, :map, required: true)
  attr(:columns, :list, default: [])
  attr(:prefix, :string, default: nil)
  attr(:label_class, :string, required: true)
  attr(:input_class, :string, required: true)

  def fields(assigns) do
    assigns = assign(assigns, :slots, Charts.slots(assigns.type))

    ~H"""
    <div :for={slot <- @slots}>
      <label class={@label_class}>
        {slot.label}
        <span :if={not slot.required} class="text-gray-400">({gettext("optional")})</span>
      </label>
      <%= if slot.kind == :number do %>
        <input
          type="number"
          step="any"
          name={name(@prefix, slot.key)}
          value={@config[slot.key]}
          class={@input_class}
        />
      <% else %>
        <select name={name(@prefix, slot.key)} class={@input_class}>
          <option value="">
            {if slot.required, do: gettext("Select field..."), else: gettext("None")}
          </option>
          <option :for={col <- @columns} value={col} selected={@config[slot.key] == col}>
            {col}
          </option>
        </select>
      <% end %>
      <p :if={slot.hint} class="mt-1 text-xs text-gray-500 dark:text-gray-400">{slot.hint}</p>
    </div>
    """
  end

  defp name(nil, key), do: key
  defp name(prefix, key), do: "#{prefix}[#{key}]"
end
