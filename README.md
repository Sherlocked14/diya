<img src="./.github/banner.svg" width="100%" alt="diya: a clay lamp whose lights come on one by one">

# Diya

Carries one person through a 23-day plan, one lamp at a time.

A diya is a small clay oil lamp. In this app every target of the day is one. Finishing a target lights its lamp, on the list and on a windowsill whose sky follows the real hour. Each day also brings one couplet in Hindi or Urdu.

I made it for myself, to get through 23 days of study. It has no accounts, no reminders and no streaks. A late day just moves the dates after it.

<p>
  <img src="docs/screenshots/today.png" width="24%" alt="Today: an arched window at evening, two of five lamps lit, Day 12 of 23">
  <img src="docs/screenshots/verse.png" width="24%" alt="A couplet by Ghalib in Urdu and Hindi, with its meaning">
  <img src="docs/screenshots/plan.png" width="24%" alt="Plan: the days with their dates and what was left unlit">
  <img src="docs/screenshots/record.png" width="24%" alt="Record: hours so far, a chart, and a line for each day">
</p>

## What it does

- **Today** shows the open day, its lamps and its verse. The window has eight skies of three hours each, every one named after a raga of that time.
- **A day stays open until I close it,** with its hours and one line for the diary. The date changes at 4 am, so a late night still belongs to the day before.
- **Plan** lists all 23 days with their expected dates, and what was left unlit.
- **Goals** are my own, every day or just once. They never hold a day open.
- **Record** adds up the hours and keeps the diary.
- **Backup** writes everything to one file, and restores it.

Everything stays on the phone. The app goes online only to fetch the plan file from this repository.

## How it is built

Flutter, for Android. Each feature has three layers:

```
lib/
  app/         start, routes, and the one place that wires everything together
  core/        database, theme, time
  shared/      widgets and wording that several features use
  features/    plan, journey, goals, record
    domain/        rules in plain Dart, with no Flutter and no database
    data/          Drift, files and the network
    presentation/  Cubits and pages
```

A test reads the imports and fails if a layer reaches where it should not.

Four choices shape the rest:

- **The plan is a file, not code.** [plan.json](assets/plan/plan.json) ships with the app and is also downloaded from here, so I can correct a day without a new release. A download is used only if it is complete, valid and newer.
- **Only facts are stored.** The database knows which lamps were lit and when a day was closed. Dates, delays and totals are worked out from that each time, so they cannot disagree.
- **A closed day keeps its own copy of the plan.** Later changes to the plan never rewrite what I did.
- **Restoring is all or nothing.** The whole file is checked first, then everything is replaced in one transaction.

Main packages: `flutter_bloc`, `go_router`, `drift`, `dio`, `get_it`.

## Run it

Needs Flutter 3.50 and an Android phone or emulator.

```bash
flutter pub get
dart run build_runner build
flutter run
```

The generated files are not in the repository, so the second step is needed.

```bash
flutter test
```

## The poets

Kabir, Abdul Rahim Khan-i-Khanan, Mir Taqi Mir, Mirza Ghalib, Haidar Ali Aatish, Bharatendu Harishchandra, Tulsidas, Momin Khan Momin, Raidas, Siraj Aurangabadi, Jaishankar Prasad, Muhammad Iqbal, Jigar Moradabadi, Nazeer Akbarabadi, Subhadra Kumari Chauhan, Vrind and Amir Khusrau.

Some of these lines were sung long before they were written down, so wordings differ, and a few are theirs by tradition. If you spot a mistake in a verse, please open an issue.

## Fonts

[Rozha One](assets/fonts/OFL-RozhaOne.txt), [Mukta](assets/fonts/OFL-Mukta.txt) and [Noto Nastaliq Urdu](assets/fonts/OFL-NotoNastaliqUrdu.txt), all under the SIL Open Font License.
