if Code.ensure_loaded?(Phoenix.Component) and
     Code.ensure_loaded?(Gettext.Backend) do
  defmodule Localize.Inputs.Date.Components do
    @moduledoc """
    HEEx components for locale-aware date form input.

    Provides `date_input/1`, `date_range_input/1`, and
    `date_range_picker/1`. Built on `calendrical` for
    multi-calendar parsing (Gregorian, Buddhist, Japanese,
    Islamic, Persian, Hebrew, ROC, …).

    ## Setup

    Add the JS hooks in your `assets/js/app.js`. The hook names
    must be `DatePicker` and `RangePicker`, the names the
    components render in `phx-hook`:

        import Hooks from "../../deps/localize_datetime_inputs/priv/static/localize_datetime_inputs.js"

        let liveSocket = new LiveSocket("/live", Socket, {
          hooks: {
            DatePicker: Hooks.DatePicker,
            RangePicker: Hooks.RangePicker
          }
        })

    The module is compiled only when the host application depends
    on `:phoenix_live_view` and `:gettext`.

    ## Tolerance of invalid input

    These components sit on the render path and never raise on
    bad input — the page always renders. Specifically:

    * **Unknown `:locale`** — renders as `en`. If a date cannot
      be formatted it renders in its ISO 8601 form
      (`2026-05-17`).

    * **Unknown `:calendar`** — date conversion uses a
      tolerant `Date.convert/2`; on failure the date is
      kept in its original calendar (typically
      `Calendar.ISO`) and rendered using whatever pattern
      lookup succeeds.

    * **Blank or unparseable `value`** — a blank value renders
      empty; text that does not parse renders as typed.
      `Localize.Inputs.Date.Parser.parse_date/2` returns
      `{:ok, nil}` for blanks and `{:error, exception}` for
      garbage, and never raises.

    * **`date_range_input/1` child fields** — derives
      `{field}_from` and `{field}_to` with
      `String.to_existing_atom/1`, and keeps the name a string
      field when the atom does not exist. No atom is created.

    * **Attribute values of the wrong type** — a map or other
      value that cannot be rendered as `:placeholder`, `:variant`,
      `:display_format` or a class attribute is dropped.

    * **`DatePickerLive` malformed cursor / month** — an invalid
      year and month for the target calendar falls back to today
      rather than crashing the LiveView.

    """

    use Phoenix.Component
    use Localize.Message.Sigils, backend: Localize.Inputs.Gettext

    # The CLDR calendar type a calendar module names, mapped to the
    # BCP 47 `Intl.DateTimeFormat` calendar identifier, so the JS
    # hook's `Intl.DateTimeFormat({ calendar: ... })` call labels
    # month and year strings correctly. Only the identifiers Intl
    # recognises are listed; anything else falls through to
    # "gregory" (the Intl default). The CLDR type is derived from
    # the module and used only for this lookup.
    @intl_calendar_map %{
      gregorian: "gregory",
      buddhist: "buddhist",
      chinese: "chinese",
      coptic: "coptic",
      dangi: "dangi",
      ethiopic: "ethiopic",
      ethiopic_amete_alem: "ethioaa",
      hebrew: "hebrew",
      indian: "indian",
      islamic: "islamic",
      islamic_civil: "islamic-civil",
      islamic_rgsa: "islamic-rgsa",
      islamic_tbla: "islamic-tbla",
      islamic_umalqura: "islamic-umalqura",
      japanese: "japanese",
      persian: "persian",
      roc: "roc"
    }

    # ── date_input + date_picker + date_range_input ──────────

    @doc """
    Locale-aware date input with a popup calendar grid.

    Renders a text input that accepts the locale's CLDR date
    patterns plus ISO-8601, paired with a calendar-icon trigger
    that opens a Gregorian month grid for picking. Selecting a
    day fills the text input (locale-formatted) and a hidden
    sibling input (ISO wire format). On submit the form
    receives the visible text under the field's name and the
    ISO date (`"YYYY-MM-DD"`) under the same name suffixed
    `_iso` (`params["event"]["starts_on_iso"]` for the field
    `event[starts_on]`).

    Server-side, parse with `Localize.Inputs.Date.Parser.parse_date/2`
    or `Localize.Date.parse/2`.

    Multi-calendar parsing works (Buddhist, Islamic, Japanese,
    etc.) — the user can type in their locale's calendar
    representation and the server parses correctly. The popup
    grid renders in Gregorian; non-Gregorian grid rendering
    is a follow-on enhancement.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:form` — the `Phoenix.HTML.Form` the field belongs to.

    * `:field` — the form field as an atom.

    * `:name` — the input's name, for an input that belongs to
      no form, such as a filter field. Takes precedence over
      `:form` and `:field`; give one or the other.

    * `:id` — the input's id. Defaults to the form field's id,
      or one derived from `:name`.

    * `:value` — explicit ISO date string or `Date`; otherwise
      pulled from `@form[@field]`.

    * `:locale` — display locale, as a string, an atom or a
      `t:Localize.LanguageTag.t/0`. Defaults to
      `Localize.get_locale/0`. It is validated once with
      `Localize.Inputs.Locale.resolve/1`; an invalid locale
      renders as `en`. The picker's button and ARIA labels are
      translated into it, and are English for a locale the
      catalog has no translations for.

    * `:min`, `:max` — ISO date strings or `Date` structs.

    * `:placeholder` — placeholder text for the text input.

    * `:display_format` — one of `:short`, `:medium` (default),
      `:long`, `:full`. Controls the locale-formatted display
      shape; the wire value is always ISO.

    * `:calendar` — the calendar module the date is shown and
      typed in, such as `Calendrical.Hebrew`. Defaults to
      `Calendar.ISO`. A value that is not a calendar module, such
      as the CLDR calendar type `:hebrew`, renders in
      `Calendar.ISO`.

    * `:variant` — `:auto` (default), `:dropdown` or `:sheet`, the
      popup's presentation.

    * `:js` — set to `false` to skip the `phx-hook` attribute.

    * `:class`, `:input_class`, `:button_class`,
      `:overlay_class` — extra classes for the input's parts.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the input
      markup.

    ### Examples

        <.date_input form={@form} field={:dob} />

        <.date_input
          form={@form}
          field={:start_date}
          min={~D[2026-01-01]}
          max={~D[2026-12-31]}
          display_format={:long}
        />

    Without a form, give the name and value directly. The
    visible field submits under the name and the ISO carrier
    under the name suffixed `_iso`, here `created_at_from` and
    `created_at_from_iso`:

        <.date_input name="created_at_from" value={@filters["created_at_from"]} />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:value, :any, default: nil)
    attr(:locale, :any, default: nil)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:placeholder, :string, default: nil)
    attr(:display_format, :atom, default: :medium, values: [:short, :medium, :long, :full])
    attr(:calendar, :atom, default: Calendar.ISO)
    attr(:variant, :atom, default: :auto, values: [:auto, :dropdown, :sheet])
    attr(:js, :boolean, default: true)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:button_class, :string, default: nil)
    attr(:overlay_class, :string, default: nil)
    attr(:rest, :global, include: ~w(disabled readonly required autofocus))

    def date_input(assigns) do
      assigns = assign_date_common(assigns)

      ~H"""
      <div
        class={["date-input-wrapper", @class]}
        id={"#{@id}-wrapper"}
        data-date-input
        data-locale={locale_attr(@locale)}
        data-first-day={first_day_attr(@locale)}
        data-display-format={atom_attr(@display_format)}
        data-calendar={intl_calendar(@calendar)}
        data-min={date_attr(@min)}
        data-max={date_attr(@max)}
        data-variant={atom_attr(@variant)}
        phx-hook={hook_name(@js, "DatePicker")}
      >
        <input
          type="text"
          inputmode="numeric"
          name={@name}
          id={@id}
          value={@formatted_value}
          class={["date-input-field", @input_class]}
          autocomplete="off"
          placeholder={@placeholder}
          aria-describedby={"#{@id}-hint"}
          {@rest}
        />
        <%!-- Canonical ISO carrier: the JS hook writes the
              picker's current selection here on every day
              click. It SUBMITS alongside the visible text
              input (as `<name>_iso`) so the server can
              prefer this lossless wire value over whatever
              the browser's `Intl.DateTimeFormat` rendered
              into the visible field (which varies by
              browser and isn't always parseable for
              non-Gregorian calendars). --%>
        <input
          type="hidden"
          name={Localize.Inputs.Field.suffixed_name(@name, "_iso")}
          id={"#{@id}-iso"}
          value={iso_attr(@value)}
          data-date-picker-value
        />
        <button
          type="button"
          class={["date-input-trigger", @button_class]}
          data-date-picker-trigger
          aria-haspopup="dialog"
          aria-expanded="false"
          aria-label={@labels.open_calendar}
        >
          <svg
            class="date-input-trigger-icon"
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
            stroke-linecap="round"
            stroke-linejoin="round"
            aria-hidden="true"
          >
            <path d="M8 2v4" /><path d="M16 2v4" />
            <rect x="3" y="4" width="18" height="18" rx="2" />
            <path d="M3 10h18" />
          </svg>
        </button>
        <div
          class={["date-picker-overlay", @overlay_class]}
          data-date-picker-overlay
          role="dialog"
          aria-label={@labels.choose_date}
          hidden
        >
          <div class="date-picker-header">
            <button
              type="button"
              class="date-picker-nav"
              data-date-picker-prev
              aria-label={@labels.previous_month}
            >‹</button>
            <span class="date-picker-month-label" data-date-picker-month-label></span>
            <button
              type="button"
              class="date-picker-nav"
              data-date-picker-next
              aria-label={@labels.next_month}
            >›</button>
            <button
              type="button"
              class="date-picker-close"
              data-date-picker-close
              aria-label={@labels.close_calendar}
            >×</button>
          </div>
          <table class="date-picker-grid" data-date-picker-grid role="grid">
          </table>
        </div>
      </div>
      """
    end

    @doc """
    Locale-aware date-range input.

    Renders two paired text inputs (from / to) inside a single
    grouped wrapper. Each is a `date_input/1`, independently
    editable, submitting under `<field>_from` and `<field>_to`
    with their `_iso` carriers.

    Server-side, parse with
    `Localize.Interval.parse/2` passing the `{from, to}`
    tuple of the two values.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    * `:form` — the `Phoenix.HTML.Form` the field belongs to.

    * `:field` — the form field as an atom. The two inputs are
      the form fields `<field>_from` and `<field>_to`.

    * `:name` — the base name, for inputs that belong to no
      form. The two inputs are named `<name>_from` and
      `<name>_to` (`filter[created_at_from]` for a nested
      `filter[created_at]`). Takes precedence over `:form` and
      `:field`.

    * `:id` — the base id; the inputs' ids are suffixed `_from`
      and `_to`.

    * `:value` — the pair as a map with `"from"` and `"to"` (or
      `:from` and `:to`) keys, each an ISO date string or
      `Date`. Otherwise each input takes its form field's value.

    * `:locale`, `:min`, `:max`, `:display_format`, `:calendar`,
      `:variant`, `:js` — passed through to both inputs.

    * `:placeholder_from`, `:placeholder_to` — placeholder text
      for each input.

    * `:class` — extra classes for the wrapper; `:input_class`,
      `:button_class`, `:overlay_class` — passed through to both
      inputs.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing both inputs.

    ### Examples

        <.date_range_input form={@form} field={:stay} />

        <.date_range_input
          form={@form}
          field={:trip}
          min={~D[2026-01-01]}
          max={~D[2026-12-31]}
        />

        <.date_range_input
          name="created_at"
          value={%{"from" => @filters["created_at_from"], "to" => @filters["created_at_to"]}}
        />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:locale, :any, default: nil)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:value, :any, default: nil)
    attr(:placeholder_from, :string, default: nil)
    attr(:placeholder_to, :string, default: nil)
    attr(:display_format, :atom, default: :medium, values: [:short, :medium, :long, :full])
    attr(:calendar, :atom, default: Calendar.ISO)
    attr(:variant, :atom, default: :auto, values: [:auto, :dropdown, :sheet])
    attr(:js, :boolean, default: true)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:button_class, :string, default: nil)
    attr(:overlay_class, :string, default: nil)

    def date_range_input(assigns) do
      assigns = assign_date_range_common(assigns)

      ~H"""
      <div class={["date-range-input-wrapper", @class]} id={"#{@id}-wrapper"} data-date-range-input>
        <.date_input
          form={@form}
          field={range_child_field(@field, "from")}
          name={Localize.Inputs.Field.suffixed_name(@name, "_from")}
          id={Localize.Inputs.Field.suffixed_name(@id, "_from")}
          value={@value_from}
          locale={@locale}
          min={@min}
          max={@max}
          display_format={@display_format}
          calendar={@calendar}
          variant={@variant}
          placeholder={@placeholder_from}
          js={@js}
          input_class={@input_class}
          button_class={@button_class}
          overlay_class={@overlay_class}
        />
        <span class="date-range-separator" aria-hidden="true">–</span>
        <.date_input
          form={@form}
          field={range_child_field(@field, "to")}
          name={Localize.Inputs.Field.suffixed_name(@name, "_to")}
          id={Localize.Inputs.Field.suffixed_name(@id, "_to")}
          value={@value_to}
          locale={@locale}
          min={@min}
          max={@max}
          display_format={@display_format}
          calendar={@calendar}
          variant={@variant}
          placeholder={@placeholder_to}
          js={@js}
          input_class={@input_class}
          button_class={@button_class}
          overlay_class={@overlay_class}
        />
      </div>
      """
    end

    @doc """
    Locale-aware date-range input with a unified popup
    calendar (click start, then click end inside the same
    grid). Pairs with the `RangePicker` JS hook.

    Renders two text inputs (visible "from" and "to") plus a
    single shared trigger and overlay. The user clicks the
    trigger to open the popup, clicks once for the start,
    hovers to preview, clicks again for the end. Both text
    inputs and both hidden ISO inputs populate.

    Submits as `params[field] = %{"from" => text, "from_iso" =>
    "YYYY-MM-DD", "to" => text, "to_iso" => "YYYY-MM-DD"}`, the
    visible text in the locale's format beside each ISO date.
    Server-side, read the ISO dates, or parse the text with
    `Localize.Interval.parse/2` passing the `{from, to}`
    tuple.

    ### Arguments

    * `assigns` — see the per-attribute documentation below.

    ### Attributes

    Same shape as `date_range_input/1`: `:form`, `:field`,
    `:name`, `:id`, `:value`, `:locale`, `:min`, `:max`,
    `:display_format`, `:calendar`, `:variant`, `:js`,
    `:class`, etc. The inputs are named `<name>[from]` and
    `<name>[to]`, with the ISO carriers `<name>[from_iso]` and
    `<name>[to_iso]`, whether the name comes from the form
    field or from `:name`.

    ### Returns

    * A `Phoenix.LiveView.Rendered` struct containing the inputs
      and the shared popup.

    ### Examples

        <.date_range_picker form={@form} field={:stay} />

        <.date_range_picker name="stay" value={%{"from" => "2026-05-01", "to" => "2026-05-07"}} />

    """
    attr(:form, Phoenix.HTML.Form, default: nil)
    attr(:field, :atom, default: nil)
    attr(:name, :string, default: nil)
    attr(:id, :string, default: nil)
    attr(:locale, :any, default: nil)
    attr(:min, :any, default: nil)
    attr(:max, :any, default: nil)
    attr(:value, :any, default: nil)
    attr(:placeholder_from, :string, default: nil)
    attr(:placeholder_to, :string, default: nil)
    attr(:display_format, :atom, default: :medium, values: [:short, :medium, :long, :full])
    attr(:calendar, :atom, default: Calendar.ISO)
    attr(:variant, :atom, default: :auto, values: [:auto, :dropdown, :sheet])
    attr(:js, :boolean, default: true)
    attr(:class, :string, default: nil)
    attr(:input_class, :string, default: nil)
    attr(:button_class, :string, default: nil)
    attr(:overlay_class, :string, default: nil)

    def date_range_picker(assigns) do
      assigns = assign_date_range_picker_common(assigns)

      ~H"""
      <div
        class={["date-range-picker", @class]}
        id={"#{@id}-wrapper"}
        data-date-input
        data-range-picker
        data-locale={locale_attr(@locale)}
        data-first-day={first_day_attr(@locale)}
        data-display-format={atom_attr(@display_format)}
        data-calendar={intl_calendar(@calendar)}
        data-min={date_attr(@min)}
        data-max={date_attr(@max)}
        data-variant={atom_attr(@variant)}
        phx-hook={hook_name(@js, "RangePicker")}
      >
        <input
          type="text"
          name={bracketed_name(@base_name, "from")}
          id={"#{@id}-from"}
          value={@formatted_from}
          class={["date-input-field", "range-from-field", @input_class]}
          autocomplete="off"
          placeholder={@placeholder_from}
        />
        <input
          type="hidden"
          name={bracketed_name(@base_name, "from_iso")}
          id={"#{@id}-from-iso"}
          value={iso_attr(@from_value)}
          data-range-picker-from
        />
        <span class="date-range-separator" aria-hidden="true">–</span>
        <input
          type="text"
          name={bracketed_name(@base_name, "to")}
          id={"#{@id}-to"}
          value={@formatted_to}
          class={["date-input-field", "range-to-field", @input_class]}
          autocomplete="off"
          placeholder={@placeholder_to}
        />
        <input
          type="hidden"
          name={bracketed_name(@base_name, "to_iso")}
          id={"#{@id}-to-iso"}
          value={iso_attr(@to_value)}
          data-range-picker-to
        />
        <button
          type="button"
          class={["date-input-trigger", @button_class]}
          data-date-picker-trigger
          aria-haspopup="dialog"
          aria-expanded="false"
          aria-label={@labels.open_calendar}
        >
          <svg
            class="date-input-trigger-icon"
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
            stroke-linecap="round"
            stroke-linejoin="round"
            aria-hidden="true"
          >
            <path d="M8 2v4" /><path d="M16 2v4" />
            <rect x="3" y="4" width="18" height="18" rx="2" />
            <path d="M3 10h18" />
          </svg>
        </button>
        <div
          class={["date-picker-overlay", @overlay_class]}
          data-date-picker-overlay
          role="dialog"
          aria-label={@labels.choose_date_range}
          hidden
        >
          <div class="date-picker-header">
            <button type="button" class="date-picker-nav" data-date-picker-prev aria-label={@labels.previous_month}>‹</button>
            <span class="date-picker-month-label" data-date-picker-month-label></span>
            <button type="button" class="date-picker-nav" data-date-picker-next aria-label={@labels.next_month}>›</button>
            <button type="button" class="date-picker-close" data-date-picker-close aria-label={@labels.close_calendar}>×</button>
          </div>
          <table class="date-picker-grid" data-date-picker-grid role="grid">
          </table>
        </div>
      </div>
      """
    end

    # ── Internal: date_input assigns ──────────────────────────

    defp assign_date_common(assigns) do
      locale = Localize.Inputs.Locale.resolve(assigns[:locale])
      %{name: name, id: id, value: value} = Localize.Inputs.Field.resolve(assigns)

      formatted =
        format_date_for_display(
          value,
          locale,
          assigns.display_format,
          Map.get(assigns, :calendar, Calendar.ISO)
        )

      assigns
      |> assign(:locale, locale)
      |> assign(:labels, picker_labels(locale))
      |> assign(:name, name)
      |> assign(:id, id)
      |> assign(:value, value)
      |> assign(:formatted_value, formatted)
      |> assign(:placeholder, string_or_nil(assigns[:placeholder]))
      |> assign(:class, class_value(assigns[:class]))
      |> assign(:input_class, class_value(assigns[:input_class]))
      |> assign(:button_class, class_value(assigns[:button_class]))
      |> assign(:overlay_class, class_value(assigns[:overlay_class]))
    end

    # The labels are looked up here, in the component's locale,
    # rather than in the template, whose expressions are evaluated
    # later, outside `with_gettext_locale/2`.
    @doc false
    def picker_labels(locale) do
      Localize.Inputs.Locale.with_gettext_locale(locale, fn ->
        %{
          open_calendar: ~t"Open calendar",
          choose_date: ~t"Choose date",
          choose_date_range: ~t"Choose date range",
          previous_month: ~t"Previous month",
          next_month: ~t"Next month",
          close_calendar: ~t"Close calendar"
        }
      end)
    end

    # The child field (`<parent>_from` or `<parent>_to`) of the
    # wrapped `<.date_input>` calls. The existing atom is used when
    # there is one, as there is when a changeset or schema defines
    # the field; otherwise the name stays a string, which
    # `Phoenix.HTML.Form` accepts as a field just as well. No atom
    # is created.
    defp range_child_field(nil, _suffix) do
      nil
    end

    defp range_child_field(parent_field, suffix) when is_atom(parent_field) do
      name = "#{parent_field}_#{suffix}"

      try do
        String.to_existing_atom(name)
      rescue
        ArgumentError -> name
      end
    end

    defp assign_date_range_common(assigns) do
      # Only a bare `:name` is passed down to the two inputs: one
      # derived from the form field would put them in name mode,
      # and they would lose their form fields' values.
      %{id: id} = Localize.Inputs.Field.resolve(Map.delete(assigns, :value))
      {value_from, value_to} = range_values(Map.get(assigns, :value))

      assigns
      |> assign_new(:name, fn -> nil end)
      |> assign(:id, id)
      |> assign(:value_from, value_from)
      |> assign(:value_to, value_to)
      |> assign(:placeholder_from, string_or_nil(assigns[:placeholder_from]))
      |> assign(:placeholder_to, string_or_nil(assigns[:placeholder_to]))
      |> assign(:class, class_value(assigns[:class]))
      |> assign(:input_class, class_value(assigns[:input_class]))
      |> assign(:button_class, class_value(assigns[:button_class]))
      |> assign(:overlay_class, class_value(assigns[:overlay_class]))
    end

    defp assign_date_range_picker_common(assigns) do
      locale = Localize.Inputs.Locale.resolve(assigns[:locale])
      %{name: base_name, id: id, value: value} = Localize.Inputs.Field.resolve(assigns)
      {from_value, to_value} = range_values(value)

      assigns
      |> assign(:locale, locale)
      |> assign(:labels, picker_labels(locale))
      |> assign(:base_name, base_name)
      |> assign(:id, id)
      |> assign(:from_value, from_value)
      |> assign(:to_value, to_value)
      |> assign(
        :formatted_from,
        format_date_for_display(from_value, locale, assigns.display_format, assigns.calendar)
      )
      |> assign(
        :formatted_to,
        format_date_for_display(to_value, locale, assigns.display_format, assigns.calendar)
      )
      |> assign(:placeholder_from, string_or_nil(assigns[:placeholder_from]))
      |> assign(:placeholder_to, string_or_nil(assigns[:placeholder_to]))
      |> assign(:class, class_value(assigns[:class]))
      |> assign(:input_class, class_value(assigns[:input_class]))
      |> assign(:button_class, class_value(assigns[:button_class]))
      |> assign(:overlay_class, class_value(assigns[:overlay_class]))
    end

    # A range value is a map with `from` and `to` keys, string or
    # atom, as a form submits it or a caller builds it. Anything
    # else is no value.
    defp range_values(%{"from" => from, "to" => to}) do
      {from, to}
    end

    defp range_values(%{from: from, to: to}) do
      {from, to}
    end

    defp range_values(_value) do
      {nil, nil}
    end

    defp format_date_for_display(nil, _locale, _format, _calendar) do
      ""
    end

    defp format_date_for_display("", _locale, _format, _calendar) do
      ""
    end

    defp format_date_for_display(%Date{} = date, locale, format, calendar) do
      # `Localize.Date.to_string/2` dispatches its CLDR pattern
      # lookup on `date.calendar`, so a `Calendar.ISO` date
      # always renders under `:gregorian` even when the
      # component received `calendar: Calendrical.Japanese`.
      # Ensure the date is in the requested calendar before
      # formatting.
      display_date = ensure_calendar(date, calendar)

      case Localize.Date.to_string(display_date, locale: locale, format: format) do
        {:ok, string} -> string
        _ -> Date.to_iso8601(date)
      end
    end

    defp format_date_for_display(string, locale, format, calendar)
         when is_binary(string) do
      # Pass `:calendar` so the parser interprets the input
      # under the requested calendar (e.g. `"令和8年5月17日"`
      # under `:japanese`) AND returns a `Date` already tagged
      # with the right calendar module — no second-stage
      # conversion needed.
      case Localize.Inputs.Date.Parser.parse_date(string, locale: locale, calendar: calendar) do
        {:ok, date} ->
          case Localize.Date.to_string(date, locale: locale, format: format) do
            {:ok, formatted} -> formatted
            _ -> string
          end

        _ ->
          string
      end
    end

    defp format_date_for_display(_, _, _, _) do
      ""
    end

    # No-op when the date is already in the requested
    # calendar; convert otherwise. A `:calendar` that is no
    # calendar module leaves the date alone, so a junk attr
    # renders rather than raising on the render path.
    defp ensure_calendar(%Date{calendar: calendar} = date, calendar) do
      date
    end

    defp ensure_calendar(%Date{} = date, calendar) when is_atom(calendar) do
      case Calendrical.validate_calendar(calendar) do
        {:ok, _calendrical_calendar} -> converted(date, calendar)
        {:error, _exception} -> date
      end
    end

    defp ensure_calendar(date, _calendar) do
      date
    end

    defp converted(date, calendar) do
      case Date.convert(date, calendar) do
        {:ok, converted} -> converted
        _ -> date
      end
    end

    defp date_attr(nil) do
      nil
    end

    defp date_attr(%Date{} = d) do
      Date.to_iso8601(d)
    end

    defp date_attr(string) when is_binary(string) do
      string
    end

    defp date_attr(_) do
      nil
    end

    defp iso_attr(%Date{} = date) do
      Date.to_iso8601(date)
    end

    defp iso_attr(string) when is_binary(string) do
      string
    end

    defp iso_attr(_value) do
      ""
    end

    defp intl_calendar(calendar) do
      Map.get(@intl_calendar_map, cldr_calendar_type(calendar), "gregory")
    end

    # A calendar module names its own CLDR calendar type.
    # `Calendrical.validate_calendar/1` answers `Calendar.ISO` as
    # `Calendrical.Gregorian`, so it is `:gregorian`; anything that
    # is no calendar falls through to `:gregorian` rather than
    # raising on the render path.
    defp cldr_calendar_type(calendar) do
      case Calendrical.validate_calendar(calendar) do
        {:ok, calendrical_calendar} -> named_cldr_calendar_type(calendrical_calendar)
        {:error, _exception} -> :gregorian
      end
    end

    defp named_cldr_calendar_type(calendar) do
      if function_exported?(calendar, :cldr_calendar_type, 0) do
        calendar.cldr_calendar_type()
      else
        :gregorian
      end
    end

    # The hook is given the validated tag's BCP 47 form (`en-AU`,
    # never the caller's `en_AU`), or nothing when not even `en`
    # validated.
    defp locale_attr(%Localize.LanguageTag{} = language_tag) do
      Localize.LanguageTag.to_string(language_tag)
    end

    defp locale_attr(_locale) do
      nil
    end

    # The locale's first day of the week, 1 (Monday) to 7 (Sunday),
    # so the hook's grid starts where Localize says rather than where
    # the browser's `Intl.Locale` week data, when it has any, does.
    defp first_day_attr(%Localize.LanguageTag{} = language_tag) do
      case Localize.Calendar.first_day_for_locale(language_tag) do
        {:ok, day} -> Integer.to_string(day)
        {:error, _exception} -> nil
      end
    end

    defp first_day_attr(_locale) do
      nil
    end

    defp atom_attr(value) when is_atom(value) and not is_nil(value) do
      Atom.to_string(value)
    end

    defp atom_attr(_value) do
      nil
    end

    defp hook_name(true, hook) do
      hook
    end

    defp hook_name(_js, _hook) do
      nil
    end

    defp bracketed_name(base_name, key) when is_binary(base_name) do
      base_name <> "[" <> key <> "]"
    end

    defp bracketed_name(_base_name, _key) do
      nil
    end

    defp string_or_nil(value) when is_binary(value) do
      value
    end

    defp string_or_nil(_value) do
      nil
    end

    # A class attribute is a string or a list of strings (and `nil`
    # or `false` for a condition that did not hold); anything else
    # is dropped rather than raised by the HTML encoder.
    defp class_value(value) when is_binary(value) do
      value
    end

    defp class_value(value) when is_list(value) do
      Enum.filter(value, &is_binary/1)
    end

    defp class_value(_value) do
      nil
    end
  end
end
