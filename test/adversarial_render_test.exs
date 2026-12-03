defmodule Localize.Inputs.Date.AdversarialRenderTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Exercises every public component with adversarial attr
  values. Asserts no `RuntimeError`, `MatchError`,
  `ArgumentError`, `FunctionClauseError`, `KeyError`, or any
  other exception. Failing this test means a consumer could
  500 the render path with junk input — a rule-2 violation
  per the project's CLAUDE.md rules.

  The fixture matrix is deliberately small and per-attr
  (not full Cartesian) to keep the suite fast; the goal is
  to catch new code paths that fail to handle each
  problematic value class, not to exhaustively test every
  combination.
  """

  alias Localize.Inputs.Date.Components
  alias Localize.Inputs.Date.Parser
  alias Localize.Inputs.Date.Validator

  # Adversarial value classes per attr type. Each list is
  # tried in turn against the targeted attr; the rest of
  # the assigns keep their happy-path values.
  @bad_atoms [nil, :"", :unknown, :__bad__]
  @bad_strings [nil, "", "garbage", "🙂", String.duplicate("a", 1000)]
  @bad_dates [nil, "", "not-a-date", "9999-99-99", %{}, [], 42]
  @bad_bounds [nil, "", "not-a-date", "9999-99-99", :"", %{}, 42]

  describe "date_input/1" do
    setup do
      _ = :__bad__
      :ok
    end

    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:date_input, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :calendar" do
      for cal <- @bad_atoms do
        assert_no_raise(fn -> render(:date_input, calendar: cal) end,
          context: "calendar=#{inspect(cal)}"
        )
      end
    end

    test "renders for every adversarial :value" do
      for value <- @bad_dates do
        assert_no_raise(fn -> render(:date_input, value: value) end,
          context: "value=#{inspect(value)}"
        )
      end
    end

    test "renders for every adversarial :min / :max" do
      for bound <- @bad_bounds do
        assert_no_raise(fn -> render(:date_input, min: bound) end,
          context: "min=#{inspect(bound)}"
        )

        assert_no_raise(fn -> render(:date_input, max: bound) end,
          context: "max=#{inspect(bound)}"
        )
      end
    end

    test "renders for every adversarial :display_format" do
      for fmt <- @bad_atoms do
        assert_no_raise(fn -> render(:date_input, display_format: fmt) end,
          context: "display_format=#{inspect(fmt)}"
        )
      end
    end
  end

  describe "date_range_input/1" do
    test "renders for adversarial :field — must NOT require pre-declared atoms" do
      # The historical regression: 0.1.1 used `String.to_existing_atom`
      # for the derived `{field}_from` / `{field}_to` child atoms,
      # which 500s when the consumer's schema hasn't loaded them.
      # `:__never_declared__` is an atom whose `_from`/`_to`
      # children deliberately don't exist anywhere; this test
      # MUST pass.
      assert_no_raise(fn -> render(:date_range_input, field: :__never_declared__) end,
        context: "field=:__never_declared__"
      )
    end

    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:date_range_input, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :calendar" do
      for cal <- @bad_atoms do
        assert_no_raise(fn -> render(:date_range_input, calendar: cal) end,
          context: "calendar=#{inspect(cal)}"
        )
      end
    end
  end

  describe "date_range_picker/1" do
    test "renders for every adversarial :locale" do
      for locale <- @bad_atoms ++ @bad_strings do
        assert_no_raise(fn -> render(:date_range_picker, locale: locale) end,
          context: "locale=#{inspect(locale)}"
        )
      end
    end

    test "renders for every adversarial :calendar" do
      for cal <- @bad_atoms do
        assert_no_raise(fn -> render(:date_range_picker, calendar: cal) end,
          context: "calendar=#{inspect(cal)}"
        )
      end
    end

    test "renders for adversarial nested from/to values" do
      for value <- @bad_dates do
        # The picker stores `:trip` as a map `%{"from" =>, "to" =>}`.
        form =
          Phoenix.HTML.FormData.to_form(%{"trip" => %{"from" => value, "to" => value}},
            as: :event
          )

        assert_no_raise(fn -> render(:date_range_picker, form: form, value: value) end,
          context: "trip=%{from: #{inspect(value)}, to: #{inspect(value)}}"
        )
      end
    end
  end

  describe "Parser.parse_date/2" do
    test "answers an error tuple for a value that is neither a string nor nil" do
      for value <- [42, 1.5, :"", :unknown, ["2026-05-16"], %{"a" => 1}, {1, 2}, true] do
        assert_no_raise(fn -> Parser.parse_date(value) end, context: "value=#{inspect(value)}")

        assert {:error, %Localize.InvalidValueError{}} = Parser.parse_date(value)
      end
    end

    test "answers an error tuple for every adversarial :calendar" do
      for calendar <- @bad_atoms do
        assert_no_raise(fn -> Parser.parse_date("2026-05-16", calendar: calendar) end,
          context: "calendar=#{inspect(calendar)}"
        )
      end
    end
  end

  describe "Validator" do
    test "validate_date/2 does not raise for any value and bound" do
      for value <- @bad_dates, bound <- @bad_bounds do
        assert_no_raise(fn -> Validator.validate_date(value, min: bound, max: bound) end,
          context: "value=#{inspect(value)} bound=#{inspect(bound)}"
        )
      end
    end

    test "validate_date_range/2 does not raise for any value" do
      for value <- @bad_dates do
        assert_no_raise(
          fn -> Validator.validate_date_range(%{start: value, end: value}, required: true) end,
          context: "range=#{inspect(value)}"
        )
      end
    end
  end

  describe "any attribute" do
    @bad_values [%{}, [1, 2], {:tuple}, 1.5, :garbage, "garbage"]

    test "every component renders for adversarial text, class and option attributes" do
      attributes = [
        :placeholder,
        :placeholder_from,
        :placeholder_to,
        :class,
        :input_class,
        :button_class,
        :overlay_class,
        :variant,
        :display_format,
        :js,
        :id,
        :name
      ]

      for component <- [:date_input, :date_range_input, :date_range_picker],
          attribute <- attributes,
          value <- @bad_values do
        assert render(component, [{attribute, value}]) == :ok
      end
    end
  end

  describe "Validator options" do
    test "a span bound or weekend list of the wrong type is ignored, not raised" do
      range = Date.range(~D[2026-05-01], ~D[2026-05-03])

      for bound <- ["5", 1.5, %{}, :five] do
        assert :ok = Validator.validate_date_range(range, min_span: bound, max_span: bound)
      end

      for days <- [6, "6,7", %{}, nil] do
        assert {:error, _} =
                 Validator.validate_date(~D[2026-05-16], not_weekend: true, weekend_days: days)
      end
    end
  end

  # ── Helpers ───────────────────────────────────────────────

  defp render(component, overrides) do
    base_form =
      Phoenix.HTML.FormData.to_form(%{"date" => "", "trip" => %{"from" => "", "to" => ""}},
        as: :event
      )

    base_assigns = %{
      __changed__: nil,
      form: base_form,
      field: :date,
      value: nil,
      locale: :en,
      min: nil,
      max: nil,
      placeholder: nil,
      placeholder_from: nil,
      placeholder_to: nil,
      display_format: :medium,
      calendar: Calendar.ISO,
      variant: :auto,
      js: true,
      class: nil,
      input_class: nil,
      button_class: nil,
      overlay_class: nil,
      rest: %{}
    }

    assigns = Map.merge(base_assigns, Map.new(overrides))

    rendered =
      case component do
        :date_input -> Components.date_input(assigns)
        :date_range_input -> Components.date_range_input(Map.put(assigns, :field, :trip))
        :date_range_picker -> Components.date_range_picker(Map.put(assigns, :field, :trip))
      end

    # Also force the rendered iodata to actually serialise —
    # some defects only surface at `Phoenix.HTML.Safe.to_iodata`.
    _ = rendered |> Phoenix.HTML.Safe.to_iodata() |> IO.iodata_to_binary()
    :ok
  end

  # A raise fails the test with its own stack trace; the context
  # names the adversarial value for a reader of the call site.
  defp assert_no_raise(fun, context: _context) do
    fun.()
  end
end
