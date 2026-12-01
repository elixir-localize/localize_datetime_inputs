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
end
