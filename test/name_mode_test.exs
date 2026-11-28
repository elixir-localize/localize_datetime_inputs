defmodule Localize.Inputs.Date.NameModeTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import Localize.Inputs.Date.Components

  describe "date_input/1 in name mode" do
    test "renders the name, a derived id, the value and the _iso carrier" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.date_input name="created_at_from" value="2026-05-17" locale={:en} />
        """)

      assert html =~ ~s|name="created_at_from"|
      assert html =~ ~s|id="created_at_from"|
      assert html =~ ~s|value="May 17, 2026"|
      assert html =~ ~s|name="created_at_from_iso"|
      assert html =~ ~s|value="2026-05-17"|
    end

    test "a nested name keeps the carrier inside the same parameters" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.date_input name="filter[created_at_from]" id="from" locale={:en} />
        """)

      assert html =~ ~s|name="filter[created_at_from]"|
      assert html =~ ~s|name="filter[created_at_from_iso]"|
      assert html =~ ~s|id="from"|
    end

    test "with neither form nor name renders an unnamed input" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.date_input locale={:en} />
        """)

      assert html =~ ~s|class="date-input-field|
      refute html =~ ~s|name="|
    end
  end

  describe "date_input/1 in form mode" do
    test "the _iso carrier is nested in the form's parameters" do
      assigns = %{form: Phoenix.HTML.FormData.to_form(%{"date" => "2026-05-17"}, as: :event)}

      html =
        rendered_to_string(~H"""
        <.date_input form={@form} field={:date} locale={:en} />
        """)

      assert html =~ ~s|name="event[date]"|
      assert html =~ ~s|name="event[date_iso]"|
      assert html =~ ~s|value="2026-05-17"|
    end
  end

  describe "date_range_input/1 in form mode" do
    test "each input takes its form field's value" do
      form =
        Phoenix.HTML.FormData.to_form(%{"trip_from" => "2026-05-01", "trip_to" => "2026-05-07"},
          as: :event
        )

      assigns = %{form: form}

      html =
        rendered_to_string(~H"""
        <.date_range_input form={@form} field={:trip} locale={:en} />
        """)

      assert html =~ ~s|name="event[trip_from]"|
      assert html =~ ~s|value="May 1, 2026"|
      assert html =~ ~s|value="May 7, 2026"|
      assert html =~ ~s|name="event[trip_to_iso]"|
    end

    test "a child field with no atom renders as a string field and creates no atom" do
      assigns = %{
        form: Phoenix.HTML.FormData.to_form(%{"zq_range_probe_from" => "2026-05-01"}, as: :event)
      }

      html =
        rendered_to_string(~H"""
        <.date_range_input form={@form} field={:zq_range_probe} locale={:en} />
        """)

      assert html =~ ~s|name="event[zq_range_probe_from]"|
      assert html =~ ~s|name="event[zq_range_probe_to]"|
      assert html =~ ~s|value="May 1, 2026"|
      assert_raise ArgumentError, fn -> String.to_existing_atom("zq_range_probe_from") end
    end
  end

  describe "date_range_input/1 in name mode" do
    test "renders <name>_from and <name>_to with their values" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.date_range_input
          name="created_at"
          value={%{"from" => "2026-05-01", "to" => ~D[2026-05-07]}}
          locale={:en}
        />
        """)

      assert html =~ ~s|name="created_at_from"|
      assert html =~ ~s|name="created_at_to"|
      assert html =~ ~s|name="created_at_from_iso"|
      assert html =~ ~s|name="created_at_to_iso"|
      assert html =~ ~s|id="created_at_from"|
      assert html =~ ~s|value="May 1, 2026"|
      assert html =~ ~s|value="May 7, 2026"|
    end

    test "a value that is not a from/to map renders empty inputs" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.date_range_input name="created_at" value="garbage" locale={:en} />
        """)

      assert html =~ ~s|name="created_at_from"|
      refute html =~ ~s|value="garbage"|
    end
  end

  describe "date_range_picker/1 in name mode" do
    test "renders <name>[from] and <name>[to] with their carriers" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.date_range_picker name="stay" value={%{from: "2026-05-01", to: "2026-05-07"}} locale={:en} />
        """)

      assert html =~ ~s|name="stay[from]"|
      assert html =~ ~s|name="stay[to]"|
      assert html =~ ~s|name="stay[from_iso]"|
      assert html =~ ~s|id="stay-from"|
      assert html =~ ~s|value="2026-05-01"|
      assert html =~ ~s|value="May 7, 2026"|
    end
  end
end
