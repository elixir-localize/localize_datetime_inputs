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

    Add the JS hooks in your `assets/js/app.js`:

        import Hooks from "localize_datetime_inputs"
        let liveSocket = new LiveSocket("/live", Socket, {
          hooks: {
            DatePicker: Hooks.DatePicker,
            DateRangePicker: Hooks.DateRangePicker
          }
        })

    ## Tolerance of invalid input

    These components sit on the render path and never raise on
    bad input — the page always renders. Specifically:

    * **Unknown `:locale`** — formatting falls back to
      whatever `Localize.Date.to_string/2` returns; on
      failure the cell renders the ISO-8601 form of the
      date (`2026-05-17`).

    * **Unknown `:calendar`** — date conversion uses a
      tolerant `Date.convert/2`; on failure the date is
      kept in its original calendar (typically
      `Calendar.ISO`) and rendered using whatever pattern
      lookup succeeds.

    * **Blank or unparseable `value`** — the visible text
      input renders empty; the hidden ISO carrier stays
      empty. `Localize.Inputs.Date.Parser.parse_date/2`
      returns `{:ok, nil}` for blanks and
      `{:error, %Localize.DateParseError{}}` for
      garbage, never raises.

    * **`date_range_input/1` child field atoms** — derives
      `{field}_from` and `{field}_to` via
      `String.to_existing_atom/1`. The atom must already
      exist (it does, because your changeset/schema defines
      it for form parsing); if it doesn't, an `ArgumentError`
      surfaces at render time and points at the missing field.

    * **`DatePickerLive` malformed cursor / month** — the
      server-rendered grid uses tolerant `safe_convert/2` and
      `safe_build_date/4` helpers. An invalid year/month
      combo for the target calendar falls back to today
      rather than 500ing the LiveView.

    """

    use Phoenix.Component
    use Localize.Message.Sigils, backend: Localize.Inputs.Gettext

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
    or `Calendrical.Date.parse/2`.

    Multi-calendar parsing works (Buddhist, Islamic, Japanese,
    etc.) — the user can type in their locale's calendar
    representation and the server parses correctly. The popup
    grid renders in Gregorian; non-Gregorian grid rendering
    is a follow-on enhancement.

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

    * `:locale` — display locale. Defaults to
      `Localize.get_locale/0`.

    * `:min`, `:max` — ISO date strings or `Date` structs.

    * `:placeholder` — placeholder text for the text input.

    * `:display_format` — one of `:short`, `:medium` (default),
      `:long`, `:full`. Controls the locale-formatted display
      shape; the wire value is always ISO.

    * `:js` — set to `false` to skip the `phx-hook` attribute.

    * `:class`, `:input_class`, `:button_class`,
      `:overlay_class` — customisation hooks.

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
        data-locale={to_string(@locale)}
        data-display-format={Atom.to_string(@display_format)}
        data-calendar={intl_calendar(@calendar)}
        data-min={date_attr(@min)}
        data-max={date_attr(@max)}
        data-variant={to_string(@variant)}
        phx-hook={if @js, do: "DatePicker"}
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
          aria-label={~t"Open calendar"}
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
          aria-label={~t"Choose date"}
          hidden
        >
          <div class="date-picker-header">
            <button
              type="button"
              class="date-picker-nav"
              data-date-picker-prev
              aria-label={~t"Previous month"}
            >‹</button>
            <span class="date-picker-month-label" data-date-picker-month-label></span>
            <button
              type="button"
              class="date-picker-nav"
              data-date-picker-next
              aria-label={~t"Next month"}
            >›</button>
            <button
              type="button"
              class="date-picker-close"
              data-date-picker-close
              aria-label={~t"Close calendar"}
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
    `Calendrical.Date.parse_range/2` passing the `{from, to}`
    tuple of the two values.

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

    * `:locale`, `:min`, `:max`, `:display_format`, `:variant`,
      `:js` — passed through to both inputs.

    * `:class`, `:input_class`, `:button_class`,
      `:overlay_class` — customisation hooks.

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
    grid). Pairs with `RangePicker` JS hook.

    Renders two text inputs (visible "from" and "to") plus a
    single shared trigger and overlay. The user clicks the
    trigger to open the popup, clicks once for the start,
    hovers to preview, clicks again for the end. Both text
    inputs and both hidden ISO inputs populate.

    Submits as `params[field] = %{"from" => "YYYY-MM-DD",
    "to" => "YYYY-MM-DD"}`. Server-side, parse with
    `Calendrical.Date.parse_range/2` passing the
    `{from, to}` tuple.

    ### Attributes

    Same shape as `date_range_input/1`: `:form`, `:field`,
    `:name`, `:id`, `:value`, `:locale`, `:min`, `:max`,
    `:display_format`, `:calendar`, `:variant`, `:js`,
    `:class`, etc. The inputs are named `<name>[from]` and
    `<name>[to]`, with the ISO carriers `<name>[from_iso]` and
    `<name>[to_iso]`, whether the name comes from the form
    field or from `:name`.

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
        data-locale={to_string(@locale)}
        data-display-format={Atom.to_string(@display_format)}
        data-calendar={intl_calendar(@calendar)}
        data-min={date_attr(@min)}
        data-max={date_attr(@max)}
        data-variant={to_string(@variant)}
        phx-hook={if @js, do: "RangePicker"}
      >
        <input
          type="text"
          name={"#{@base_name}[from]"}
          id={"#{@id}-from"}
          value={@formatted_from}
          class={["date-input-field", "range-from-field", @input_class]}
          autocomplete="off"
          placeholder={@placeholder_from}
        />
        <input
          type="hidden"
          name={"#{@base_name}[from_iso]"}
          id={"#{@id}-from-iso"}
          value={iso_attr(@from_value)}
          data-range-picker-from
        />
        <span class="date-range-separator" aria-hidden="true">–</span>
        <input
          type="text"
          name={"#{@base_name}[to]"}
          id={"#{@id}-to"}
          value={@formatted_to}
          class={["date-input-field", "range-to-field", @input_class]}
          autocomplete="off"
          placeholder={@placeholder_to}
        />
        <input
          type="hidden"
          name={"#{@base_name}[to_iso]"}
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
          aria-label={~t"Open calendar"}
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
          aria-label={~t"Choose date range"}
          hidden
        >
          <div class="date-picker-header">
            <button type="button" class="date-picker-nav" data-date-picker-prev aria-label={~t"Previous month"}>‹</button>
            <span class="date-picker-month-label" data-date-picker-month-label></span>
            <button type="button" class="date-picker-nav" data-date-picker-next aria-label={~t"Next month"}>›</button>
            <button type="button" class="date-picker-close" data-date-picker-close aria-label={~t"Close calendar"}>×</button>
          </div>
          <table class="date-picker-grid" data-date-picker-grid role="grid">
          </table>
        </div>
      </div>
      """
    end

    # ── Internal: date_input assigns ──────────────────────────

    defp assign_date_common(assigns) do
      locale = assigns[:locale] || Localize.get_locale()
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
      |> assign(:name, name)
      |> assign(:id, id)
      |> assign(:value, value)
      |> assign(:formatted_value, formatted)
      |> assign_new(:placeholder, fn -> nil end)
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:input_class, fn -> nil end)
      |> assign_new(:button_class, fn -> nil end)
      |> assign_new(:overlay_class, fn -> nil end)
    end

    # Compute the child field atom (`:<parent>_from` or
    # `:<parent>_to`) for the wrapped `<.date_input>` calls.
    #
    # `@field` is a component attr — bounded by source code,
    # not a value sourced from URL/form/HTTP/JSON, so the
    # atom-table-safety rule (no `to_atom` on untrusted
    # input) doesn't apply. We still prefer
    # `String.to_existing_atom/1` because the consumer's
    # changeset/schema typically declares these fields; if
    # neither side has loaded the atom yet (e.g. an isolated
    # render in a test or a standalone playground page),
    # fall back to `String.to_atom/1` so the component
    # renders rather than 500ing.
    defp range_child_field(nil, _suffix) do
      nil
    end

    defp range_child_field(parent_field, suffix) when is_atom(parent_field) do
      name = "#{parent_field}_#{suffix}"

      try do
        String.to_existing_atom(name)
      rescue
        ArgumentError -> String.to_atom(name)
      end
    end

    defp assign_date_range_common(assigns) do
      %{name: name, id: id} = Localize.Inputs.Field.resolve(Map.delete(assigns, :value))
      {value_from, value_to} = range_values(Map.get(assigns, :value))

      assigns
      |> assign(:name, name)
      |> assign(:id, id)
      |> assign(:value_from, value_from)
      |> assign(:value_to, value_to)
      |> assign_new(:placeholder_from, fn -> nil end)
      |> assign_new(:placeholder_to, fn -> nil end)
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:input_class, fn -> nil end)
      |> assign_new(:button_class, fn -> nil end)
      |> assign_new(:overlay_class, fn -> nil end)
    end

    defp assign_date_range_picker_common(assigns) do
      locale = assigns[:locale] || Localize.get_locale()
      %{name: base_name, id: id, value: value} = Localize.Inputs.Field.resolve(assigns)
      {from_value, to_value} = range_values(value)

      assigns
      |> assign(:locale, locale)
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
      |> assign_new(:placeholder_from, fn -> nil end)
      |> assign_new(:placeholder_to, fn -> nil end)
      |> assign_new(:class, fn -> nil end)
      |> assign_new(:input_class, fn -> nil end)
      |> assign_new(:button_class, fn -> nil end)
      |> assign_new(:overlay_class, fn -> nil end)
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

    defp format_date_for_display(nil, _locale, _format, _calendar), do: ""
    defp format_date_for_display("", _locale, _format, _calendar), do: ""

    defp format_date_for_display(%Date{} = date, locale, format, cldr_calendar) do
      # `Localize.Date.to_string/2` dispatches its CLDR pattern
      # lookup on `date.calendar`, so a `Calendar.ISO` date
      # always renders under `:gregorian` even when the
      # component received `calendar: Calendrical.Japanese`.
      # Ensure the date is in the requested calendar before
      # formatting.
      display_date = ensure_calendar(date, cldr_calendar)

      case Localize.Date.to_string(display_date, locale: locale, format: format) do
        {:ok, string} -> string
        _ -> Date.to_iso8601(date)
      end
    end

    defp format_date_for_display(string, locale, format, cldr_calendar)
         when is_binary(string) do
      # Pass `:calendar` so the parser interprets the input
      # under the requested calendar (e.g. `"令和8年5月17日"`
      # under `:japanese`) AND returns a `Date` already tagged
      # with the right calendar module — no second-stage
      # conversion needed.
      case Localize.Inputs.Date.Parser.parse_date(string, locale: locale, calendar: cldr_calendar) do
        {:ok, date} ->
          case Localize.Date.to_string(date, locale: locale, format: format) do
            {:ok, formatted} -> formatted
            _ -> string
          end

        _ ->
          string
      end
    end

    defp format_date_for_display(_, _, _, _), do: ""

    # No-op when the date is already in the requested
    # calendar; convert otherwise. A `:calendar` that is no
    # calendar module leaves the date alone, so a junk attr
    # renders rather than raising on the render path.
    defp ensure_calendar(%Date{calendar: calendar} = date, calendar), do: date

    defp ensure_calendar(%Date{} = date, calendar) when is_atom(calendar) do
      if calendar_module?(calendar) do
        converted(date, calendar)
      else
        date
      end
    end

    defp ensure_calendar(date, _calendar), do: date

    defp converted(date, calendar) do
      case Date.convert(date, calendar) do
        {:ok, converted} -> converted
        _ -> date
      end
    end

    defp date_attr(nil), do: nil
    defp date_attr(%Date{} = d), do: Date.to_iso8601(d)
    defp date_attr(string) when is_binary(string), do: string
    defp date_attr(_), do: nil

    defp iso_attr(%Date{} = date) do
      Date.to_iso8601(date)
    end

    defp iso_attr(string) when is_binary(string) do
      string
    end

    defp iso_attr(_value) do
      ""
    end

    # Map the CLDR calendar type a calendar module names to the
    # corresponding BCP-47
    # `Intl.DateTimeFormat` calendar identifier so the JS
    # hook's `Intl.DateTimeFormat({ calendar: ... })` call
    # produces correctly-labelled month/year strings. Only
    # the identifiers Intl recognises are returned; anything
    # else falls through to "gregory" (the Intl default).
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

    defp intl_calendar(calendar),
      do: Map.get(@intl_calendar_map, cldr_calendar_type(calendar), "gregory")

    # A calendar module names its own CLDR calendar type.
    # `Calendar.ISO`, which Calendrical did not compile, is
    # `:gregorian`; anything that is no calendar falls through to
    # it rather than raising on the render path.
    defp cldr_calendar_type(Calendar.ISO), do: :gregorian

    defp cldr_calendar_type(calendar) when is_atom(calendar) do
      if calendar_module?(calendar) and function_exported?(calendar, :cldr_calendar_type, 0) do
        calendar.cldr_calendar_type()
      else
        :gregorian
      end
    end

    defp cldr_calendar_type(_calendar), do: :gregorian

    # `Calendrical.calendar_module?/1` is false for `Calendar.ISO`,
    # which Calendrical did not compile, so it is named here.
    defp calendar_module?(Calendar.ISO), do: true

    defp calendar_module?(calendar) when is_atom(calendar),
      do: Calendrical.calendar_module?(calendar)
  end
end
