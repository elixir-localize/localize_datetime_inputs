defmodule Localize.Inputs.Date.DatePickerLiveTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias Localize.Inputs.Date.Components.DatePickerLive

  defp render_picker(options) do
    form = Phoenix.Component.to_form(%{"date" => "2026-05-17"}, as: :event)

    render_component(
      DatePickerLive,
      Keyword.merge([id: "picker", form: form, field: :date, open: true], options)
    )
  end

  defp weekday_names(html) do
    ~r/<th[^>]*scope="col"[^>]*>\s*([^<]*?)\s*<\/th>/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
  end

  test "an en grid starts its week on Sunday" do
    assert weekday_names(render_picker(locale: "en")) == ~w(S M T W T F S)
  end

  test "a de grid starts its week on Monday with German names" do
    assert weekday_names(render_picker(locale: "de")) == ~w(M D M D F S S)
  end

  test "a grid in another calendar module has its weekday names" do
    html = render_picker(locale: "en", calendar: Calendrical.Hebrew)
    assert weekday_names(html) == ~w(S M T W T F S)
  end

  test "a CLDR calendar type renders in Calendar.ISO rather than raising" do
    for calendar <- [:hebrew, "hebrew", :""] do
      assert weekday_names(render_picker(locale: "en", calendar: calendar)) == ~w(S M T W T F S)
    end
  end

  defp cell_isos(html) do
    ~r/phx-value-iso="(\d{4}-\d{2}-\d{2})"/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
  end

  describe "grid columns" do
    # The oracle is the ISO weekday of each cell's Gregorian date and
    # the locale's CLDR first day (en Sunday, de Monday, fa Saturday),
    # independent of how a calendar module numbers its own week.
    @calendars [
      Calendar.ISO,
      Calendrical.Gregorian,
      Calendrical.Hebrew,
      Calendrical.Persian,
      Calendrical.Islamic.Civil,
      Calendrical.Islamic.UmmAlQura,
      Calendrical.Coptic,
      Calendrical.Ethiopic,
      Calendrical.Chinese,
      Calendrical.Korean,
      Calendrical.Japanese,
      Calendrical.Buddhist,
      Calendrical.Roc,
      Calendrical.Indian,
      Calendrical.Julian
    ]

    test "every cell sits under its own weekday in every calendar and locale" do
      {:ok, fiscal} = Calendrical.FiscalYear.calendar_for(:AU)

      for calendar <- [fiscal | @calendars],
          {locale, first_day} <- [{"en", 7}, {"de", 1}, {"fa", 6}] do
        isos = cell_isos(render_picker(locale: locale, calendar: calendar))

        assert length(isos) == 42
        assert "2026-05-17" in isos

        for {iso, index} <- Enum.with_index(isos) do
          expected = rem(first_day - 1 + rem(index, 7), 7) + 1

          assert Date.day_of_week(Date.from_iso8601!(iso)) == expected,
                 "#{inspect(calendar)} #{locale}: #{iso} is in column #{rem(index, 7)}"
        end
      end
    end
  end

  describe "month navigation" do
    defp navigate(event, cursor, calendar) do
      socket =
        struct!(Phoenix.LiveView.Socket,
          assigns: %{__changed__: %{}, cursor: cursor, calendar_module: calendar}
        )

      {:noreply, socket} = DatePickerLive.handle_event(event, %{}, socket)
      socket.assigns.cursor
    end

    test "steps through the thirteenth month of a Hebrew leap year" do
      # 5787 is a leap year of the 19-year cycle ((7 * 5787 + 1) mod 19 < 7); 5788 is not.
      assert navigate("next_month", %{year: 5787, month: 12}, Calendrical.Hebrew) == %{
               year: 5787,
               month: 13
             }

      assert navigate("next_month", %{year: 5787, month: 13}, Calendrical.Hebrew) == %{
               year: 5788,
               month: 1
             }

      assert navigate("prev_month", %{year: 5788, month: 1}, Calendrical.Hebrew) == %{
               year: 5787,
               month: 13
             }

      assert navigate("next_month", %{year: 5788, month: 12}, Calendrical.Hebrew) == %{
               year: 5789,
               month: 1
             }
    end

    test "steps through the thirteenth month of every Coptic and Ethiopic year" do
      for calendar <- [Calendrical.Coptic, Calendrical.Ethiopic] do
        assert navigate("next_month", %{year: 1743, month: 12}, calendar) == %{
                 year: 1743,
                 month: 13
               }

        assert navigate("prev_month", %{year: 1744, month: 1}, calendar) == %{
                 year: 1743,
                 month: 13
               }
      end
    end

    test "wraps a Gregorian year at twelve months" do
      assert navigate("next_month", %{year: 2026, month: 12}, Calendar.ISO) == %{
               year: 2027,
               month: 1
             }

      assert navigate("prev_month", %{year: 2027, month: 1}, Calendar.ISO) == %{
               year: 2026,
               month: 12
             }
    end
  end

  describe "the ISO carrier and name mode" do
    test "the ISO date submits under the field name suffixed _iso" do
      html = render_picker(locale: "en")
      assert html =~ ~s(name="event[date_iso]")
      assert html =~ ~s(value="2026-05-17")
    end

    test "renders without a form, from a bare name and value" do
      html =
        render_component(DatePickerLive,
          id: "filter-picker",
          name: "filter[date]",
          value: "2026-05-17",
          open: true
        )

      assert html =~ ~s(name="filter[date]")
      assert html =~ ~s(name="filter[date_iso]")
      assert "2026-05-17" in cell_isos(html)
    end

    test "renders with neither a form nor a name" do
      assert render_component(DatePickerLive, id: "bare-picker") =~ "date-picker-live"
    end

    test "ignores a select_day without an ISO string" do
      socket = struct!(Phoenix.LiveView.Socket, assigns: %{__changed__: %{}})

      for params <- [%{}, %{"iso" => ["2026-05-17"]}, %{"iso" => %{}}] do
        assert {:noreply, ^socket} = DatePickerLive.handle_event("select_day", params, socket)
      end
    end
  end

  test "its labels are in its locale" do
    html = render_picker(locale: "it")
    assert html =~ ~s|aria-label="Apri calendario"|
    assert html =~ ~s|aria-label="Mese successivo"|
  end
end
