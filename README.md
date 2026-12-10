# Localize.Inputs.Date

Locale-aware date form input components for Phoenix LiveView, built on top of [`localize`](https://hex.pm/packages/localize), [`calendrical`](https://hex.pm/packages/calendrical), and [`localize_inputs_core`](https://hex.pm/packages/localize_inputs_core). For number and unit-of-measure inputs install [`localize_number_inputs`](https://hex.pm/packages/localize_number_inputs) alongside.

## Features

* **`<.date_input>`** — locale-formatted text input and popup calendar grid. Accepts the locale's CLDR short, medium, long and full date patterns plus ISO-8601.

* **`<.date_range_input>` and `<.date_range_picker>`** — a pair of date inputs, and a pair that shares one popup where the user clicks the start and then the end.

* **`DatePickerLive`** — a server-rendered LiveComponent whose grid follows the calendar's own months: thirteen in a Hebrew leap year, Esfand of 29 or 30 days, and so on.

* **Server-side parsing and validation** — [`Localize.Inputs.Date.Parser`](https://hexdocs.pm/localize_datetime_inputs/Localize.Inputs.Date.Parser.html) reads the locale's CLDR date formats and ISO 8601; [`Localize.Inputs.Date.Validator`](https://hexdocs.pm/localize_datetime_inputs/Localize.Inputs.Date.Validator.html) checks bounds, spans and weekend days.

* **Form or bare name** — every component takes a `Phoenix.HTML.Form` and a field, or a plain `name` and `value` for inputs that belong to no changeset, such as a filter bar.

* **Multi-calendar** — a `:calendar` attribute takes a calendar module, such as `Calendrical.Hebrew`, `Calendrical.Japanese` or `Calendrical.Islamic.Civil`, and defaults to `Calendar.ISO`. Users type dates in that calendar and the server parses them in it.

## Supported Elixir and OTP versions

`localize_datetime_inputs` supports **Elixir 1.17** and later on **OTP 26** and later.

## Installation

```elixir
def deps do
  [
    {:localize_datetime_inputs, "~> 0.4"},

    # The HEEx components need all three:
    {:phoenix_html, "~> 4.0"},
    {:phoenix_live_view, "~> 1.0"},
    {:gettext, "~> 1.0"}
  ]
end
```

## Quick start

```heex
<.date_input form={@form} field={:dob} />

<.date_input
  form={@form}
  field={:start_date}
  min={~D[2026-01-01]}
  max={~D[2026-12-31]}
  display_format={:long}
/>

<.date_range_input form={@form} field={:vacation} />

<.date_input form={@form} field={:dob} calendar={Calendrical.Hebrew} locale={:"he-IL"} />

<.date_range_input name="created_at" value={%{"from" => @from, "to" => @to}} />
```

Without a form, an input submits its text under its name and the ISO date under the name suffixed `_iso`: the range above sends `created_at_from`, `created_at_from_iso`, `created_at_to` and `created_at_to_iso`.

Import the components with `import Localize.Inputs.Date.Components` in your view module. Read the ISO date on the server, or parse the visible text in the locale:

```elixir
iex> Localize.Inputs.Date.Parser.parse_date("16.05.2026", locale: :de)
{:ok, ~D[2026-05-16]}

iex> Localize.Inputs.Date.Parser.parse_date("2026-05-16", locale: :en, calendar: Calendrical.Hebrew)
{:ok, ~D[5786-08-29 Calendrical.Hebrew]}

iex> {:error, error} = Localize.Inputs.Date.Validator.validate_date(~D[2026-05-16], not_weekend: true)
iex> error.errors
[weekend: "must not fall on a weekend"]
```

A `:calendar` is always a calendar module, never a CLDR calendar type: one CLDR type can name several calendars — `:gregorian` names both `Calendar.ISO` and `Calendrical.Gregorian` — so `calendar={:hebrew}` is refused rather than resolved on your behalf.

## CSS

```css
@import "../../deps/localize_inputs_core/priv/static/localize_inputs_core.css";
@import "../../deps/localize_datetime_inputs/priv/static/localize_datetime_inputs.css";
```

The token set is in `localize_inputs_core`; this package just adds component-specific rules.

## JavaScript

```javascript
import Hooks from "localize_datetime_inputs"

new LiveSocket("/live", Socket, {
  hooks: { DatePicker: Hooks.DatePicker, RangePicker: Hooks.RangePicker }
})
```

`"localize_datetime_inputs"` resolves because Phoenix's generated esbuild config puts `deps` on `NODE_PATH`, as it does for `"phoenix_html"`. If your build doesn't, import `"../../deps/localize_datetime_inputs/priv/static/localize_datetime_inputs.js"` instead.

The hook names must be `DatePicker` and `RangePicker`, the names the components render in `phx-hook`. The date picker grid uses the browser's built-in `Intl.DateTimeFormat`, with no JavaScript peer dependencies, and starts its week on the locale's first day as Localize gives it. Without the hooks loaded the input still works as a plain text field; the server-side parser accepts whatever the user typed on submit.

## Documentation

* **[Localize.Inputs.Date.Components](https://hexdocs.pm/localize_datetime_inputs/Localize.Inputs.Date.Components.html)** — the `<.date_input>`, `<.date_range_input>` and `<.date_range_picker>` components and their attributes.

* **[Localize.Inputs.Date.Components.DatePickerLive](https://hexdocs.pm/localize_datetime_inputs/Localize.Inputs.Date.Components.DatePickerLive.html)** — the server-rendered multi-calendar grid.

* **[Localize.Inputs.Date.Parser](https://hexdocs.pm/localize_datetime_inputs/Localize.Inputs.Date.Parser.html)** — server-side parsing of a locale-formatted date string.

* **[Localize.Inputs.Date.Validator](https://hexdocs.pm/localize_datetime_inputs/Localize.Inputs.Date.Validator.html)** — bounds, span and weekday validation of a parsed date.

Full documentation is at [https://hexdocs.pm/localize_datetime_inputs](https://hexdocs.pm/localize_datetime_inputs).

## License

Apache License 2.0; see [LICENSE.md](https://github.com/elixir-localize/localize_datetime_inputs/blob/v0.4.1/LICENSE.md).
