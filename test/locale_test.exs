defmodule Localize.Inputs.Date.LocaleTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias Localize.Inputs.Date.Components

  # The hook reads `data-locale` as a BCP 47 language tag. The
  # rendered value must be the validated tag's own serialisation,
  # and it must validate back to the same locale.
  defp assert_rendered_locale(html, expected) do
    [_, rendered] = Regex.run(~r/data-locale="([^"]*)"/, html)
    {:ok, expected_tag} = Localize.validate_locale(expected)
    {:ok, rendered_tag} = Localize.validate_locale(rendered)

    assert rendered_tag.resolved_locale_id == expected_tag.resolved_locale_id
    assert rendered === Localize.LanguageTag.to_string(expected_tag)
  end

  defp render_date(locale) do
    render_component(&Components.date_input/1, name: "d", locale: locale, value: ~D[2026-05-17])
  end

  test "a POSIX locale name reaches the hook as its language tag" do
    html = render_date("en_AU")
    assert_rendered_locale(html, :"en-AU")
    assert html =~ ~s|value="17 May 2026"|
  end

  test "an atom, a string and a tag render the same locale" do
    {:ok, tag} = Localize.validate_locale("en-AU")
    assert_rendered_locale(render_date(:"en-AU"), tag)
    assert_rendered_locale(render_date("en-AU"), tag)
    assert_rendered_locale(render_date(tag), tag)
  end

  test "an invalid locale renders as en rather than as the caller's text" do
    html = render_date("xx-ZZ")
    assert_rendered_locale(html, :en)
    assert html =~ ~s|value="May 17, 2026"|
  end

  test "the range picker validates its locale too" do
    html =
      render_component(&Components.date_range_picker/1,
        name: "r",
        locale: "pt_BR",
        value: %{"from" => ~D[2026-05-17], "to" => ~D[2026-05-20]}
      )

    assert_rendered_locale(html, :"pt-BR")
  end

  defp aria_labels(html) do
    ~r/aria-label="([^"]+)"/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
  end

  test "the date input's labels are in its locale" do
    assert aria_labels(render_date("de")) ==
             [
               "Kalender öffnen",
               "Datum auswählen",
               "Vorheriger Monat",
               "Nächster Monat",
               "Kalender schließen"
             ]

    assert "カレンダーを開く" in aria_labels(render_date(:ja))
  end

  test "the labels follow the component's locale, not the backend's process locale" do
    Gettext.put_locale(Localize.Inputs.Gettext, "fr")
    assert "Open calendar" in aria_labels(render_date("en"))
    assert "Abrir calendario" in aria_labels(render_date("es-MX"))
  end

  test "a locale without a catalog has English labels" do
    assert "Open calendar" in aria_labels(render_date("ko"))
    assert "Open calendar" in aria_labels(render_date("xx-ZZ"))
  end

  test "the range picker's labels are in its locale" do
    html = render_component(&Components.date_range_picker/1, name: "r", locale: "pl", value: nil)
    assert "Wybierz zakres dat" in aria_labels(html)
    assert "Zamknij kalendarz" in aria_labels(html)
  end

  test "the paired range inputs' labels are in their locale" do
    html =
      render_component(&Components.date_range_input/1, name: "trip", locale: "sv", value: nil)

    assert "Öppna kalender" in aria_labels(html)
  end
end
