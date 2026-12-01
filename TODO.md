# TODO

Work on the locale-aware date inputs. Items 32 and 33 come from the Mishka CMS review in `~/Development/localize/mishka-gaps.md`; the time and datetime inputs are designed in [plans/time-and-datetime-inputs.md](plans/time-and-datetime-inputs.md).

## Done

* [x] **Weekday names by calendar module** — `DatePickerLive` calls `Localize.Calendar.days/2` with the grid's calendar module and matches `{:ok, day}` from `first_day_for_locale/1`; requires localize ~> 1.12. 2026-12-01, unreleased.

* [x] **Validated locale** — the components resolve `:locale` through `Localize.Inputs.Locale.resolve/1`, so the hook gets the language tag (`en-AU`, not `en_AU`) and an invalid locale renders as `en`. 2026-11-30, unreleased.

* [x] **Name and value mode** — bare `:name`, `:id` and `:value` in place of `:form` and `:field`, through `Localize.Inputs.Field` in `localize_inputs_core`. 2026-11-28, unreleased.
