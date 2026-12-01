defmodule Localize.Inputs.Date.LocaleTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias Localize.Inputs.Date.Components

  defp data_locale(html) do
    [_, locale] = Regex.run(~r/data-locale="([^"]*)"/, html)
    locale
  end

  defp render_date(locale) do
    render_component(&Components.date_input/1, name: "d", locale: locale, value: ~D[2026-05-17])
  end

  test "a POSIX locale name reaches the hook as its language tag" do
    html = render_date("en_AU")
    assert data_locale(html) == "en-AU"
    assert html =~ ~s|value="17 May 2026"|
  end

  test "an atom, a string and a tag render the same locale" do
    {:ok, tag} = Localize.validate_locale("en-AU")
    assert data_locale(render_date(:"en-AU")) == data_locale(render_date(tag))
  end

  test "an invalid locale renders as en rather than as the caller's text" do
    html = render_date("xx-ZZ")
    assert data_locale(html) == "en"
    assert html =~ ~s|value="May 17, 2026"|
  end

  test "the range picker validates its locale too" do
    html =
      render_component(&Components.date_range_picker/1,
        name: "r",
        locale: "pt_BR",
        value: %{"from" => ~D[2026-05-17], "to" => ~D[2026-05-20]}
      )

    assert data_locale(html) == "pt-BR"
  end
end
