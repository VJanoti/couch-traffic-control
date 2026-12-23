# Couch Traffic Control

**Incoming 747. Look out the window.**

One day a 747 flew right past my window and I only saw it by luck, so I built an app to warn me about the next one.

Couch Traffic Control watches the aircraft around you and alerts you on your Mac when a Boeing 747 or an Airbus A380 is about to cross your view. The alert comes up to 10 minutes early, so you have time to get off the couch. It tells you where to look and how long the aircraft stays in sight.

![Map of London with the angle a window can see shaded, and a FedEx 777 flying through it](images/map.png)

You can also choose other aircraft, by model or by airline. The app has 28 models, each with a blueprint and a tip to recognize it, and 162 airlines.

![The list of models next to the blueprint of the Boeing 747](images/picker.png)

It works in any city, and it is free and open source.

## Install

You need macOS 26 or later and Apple's command line tools. You do not need Xcode, an account or an API key.

1. Download the code from Code > Download ZIP and unzip it.
2. If you do not have Apple's tools yet, run `xcode-select --install` in Terminal.
3. In Terminal, type `zsh ` (with the space), drag the `build.sh` file into the window and press Enter. In a few seconds, "Couch Traffic Control.app" shows up in the same folder.
4. Open the app and allow notifications.

## Set up

1. Search for your address, with the city, and click where your window is. Then click something you can see right in the middle of it.
2. Set "Sky starts at" to the height where the buildings end. A fist at arm's length covers about 10°.
3. In "Altitude above sea level", enter the elevation of your city plus 3 m per floor. If it is wrong, every height the app shows is wrong too.
4. In "Choose models and airlines", check what you want to see. An aircraft triggers an alert when its model or its airline is checked.
5. Prefer "Alert 1 min before". The earlier the alert, the more often the aircraft turns before it reaches you.
6. To hear only about low aircraft, turn on "Limit altitude" and choose the limit, in feet above sea level. What counts is the altitude predicted for when the aircraft enters your view.
7. Click "Save".
8. To test it, turn on "Every aircraft, for testing" for a few minutes.

To start the app with your Mac, click the airplane in the menu bar and check "Open at login".

## See it from your window

Click an aircraft on the map, or a flight in "On the way". While the aircraft is in the shaded area of the map, the app draws the view from your window. The circle shows where to look and the dotted line shows where the aircraft goes in the next 30 seconds.

<img src="images/window-view.png" width="322" alt="A United 787-9 circled in the sky above the buildings, with a dotted line to the left, and its route, registration, altitude and speed below">

Below the picture are the route, registration, altitude and speed. The route is the usual one for that flight number and can be out of date.

The position between readings is an estimate. The sky follows the time of day and starts at the angle you set, but the buildings are only an illustration and the aircraft is drawn larger than you will see it.

## If an alert does not show up

Click "Send a test alert". If nothing appears, a Focus mode such as Do Not Disturb is probably holding it. Add the app to the allowed ones in System Settings > Focus.

The app only watches while your Mac is awake and online. It sees the aircraft picked up by volunteers' antennas, so remote areas may have gaps.

## Predictions

In any city, the app predicts that each aircraft will fly straight or finish the turn set on its autopilot. Jets that have just taken off are expected to climb at about 1,800 ft/min, the average of the departures from São Paulo.

São Paulo is the only city with route prediction for now. There, the app also compares each aircraft with others that flew the same way before, and shows how often each model and airline comes by. The routes reduced false alerts in a test with 4 hours of São Paulo traffic:

| Alert | False alerts with routes | False alerts without routes |
| --- | --- | --- |
| 1 min before | 7% | 13% |
| 3 min before | 27% | 45% |

To add your city:

1. Run `Tools/fetch_history.py` for each day you want to include. Each one downloads about 3.5 GB.
2. Run `Tools/make_region.py` to create the folder of the city in `Regions`.
3. Run `build.sh` again. The app uses the city closest to your window, up to 100 km away.

## Data

Positions come from adsb.fi, with adsb.lol as a backup. Both receive a point rounded to half a degree, and the location of your window stays on your Mac. When you select a flight, adsb.lol also gets its callsign, to look up the route. The map and the address search are Apple's.

The São Paulo routes and frequencies come from the [adsb.lol history](https://github.com/adsblol/globe_history_2026) of December 19 to 21, 2026. The files only keep positions, altitudes and totals. Frequencies count the flights within 30 km of the city center. About 10% of them came without a model and are left out of the model counts.

Magnetic north comes from NOAA's World Magnetic Model 2025.

## Contribute

Send a pull request. `build.sh` compiles, runs the tests and assembles the app. If you change the predictions, compare before and after with `Tools/replay.swift`.

Open ideas:

1. Windows and Linux versions
2. iPhone and Android versions
3. Alerts by Telegram, Slack or email
4. Route prediction for other cities

## License

The code is open source under the [MIT license](LICENSE). The files in `Regions` follow the [ODbL](Regions/LICENSE.md), the license of adsb.lol. adsb.fi only allows personal, non-commercial use of its data and asks for credit with a link.
