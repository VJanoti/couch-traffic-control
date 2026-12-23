# Couch Traffic Control

**Incoming 747. Look out the window.**

One day a 747 flew right past my window, and I only caught it by luck. I did not want to leave the next one to chance.

Couch Traffic Control watches the aircraft around you and calls you when a Boeing 747 or an Airbus A380 is about to cross your view. The alert reaches your Mac up to 10 minutes early and tells you which side to look at, how high, and how long the giant stays in sight. Plenty of time to get off the couch and beat it to the window.

Into something else? Pick from 28 models, from the Cessna Caravan to the A380, and 162 airlines. Every model comes with a blueprint and a tip to recognize it.

![The list of models next to the blueprint of the Boeing 747](images/picker.png)

It works in any city. Mark your window on the map, point to what you see through it, and the app works out who is about to fly through your piece of sky.

It is free, open source and needs no account. The flight networks never get the location of your window.

## Install

You need macOS 26 or later and Apple's command line tools. No Xcode, account or API key.

1. Download the code from Code > Download ZIP and unzip it.
2. If you do not have Apple's tools yet, run `xcode-select --install` in Terminal.
3. In Terminal, type `zsh ` (with the space), drag the `build.sh` file into the window and press Enter. In a few seconds, "Couch Traffic Control.app" shows up in the same folder.
4. Open the app and allow notifications.

## Set up

1. Search for your address, with the city, and click where your window is. Then click something you can see right in the middle of it.
2. Set "Sky starts at" to the height where the buildings end. A fist at arm's length covers about 10°.
3. In "Window altitude", enter your height above sea level: the elevation of your city plus 3 m per floor.
4. In "Choose models and airlines", check what you want to see. You get an alert when the aircraft is one of the checked models or belongs to one of the checked airlines.
5. Prefer "Alert 1 min before". The earlier the alert, the more often the aircraft turns before it reaches you.
6. Click "Save".
7. To see it working, turn on "Every aircraft, for testing" for a few minutes.

To start the app with your Mac, click the little airplane in the menu bar and check "Open at login".

## If an alert does not show up

Click "Send a test alert". If nothing appears, a Focus mode or Do Not Disturb is holding it. Add the app to the allowed ones in System Settings > Focus.

The app only watches while your Mac is awake and online. It sees the aircraft picked up by volunteers' antennas, so remote areas may have gaps.

## Predictions

Everywhere, the app follows each aircraft in a straight line and through the turns set on its autopilot.

São Paulo is the only city with route prediction for now. There, the app also compares each aircraft with the ones that flew the same way before, and shows how often each model and airline comes by. In 4 hours of São Paulo traffic, with routes learned on other days, this is the share of alerts that turned out to be false:

| Alert | With routes | Without routes |
| --- | --- | --- |
| 1 min before | 7% | 13% |
| 3 min before | 27% | 45% |

To add your city:

1. Run `Tools/fetch_history.py` for each day you want to include. Each one downloads about 3.5 GB.
2. Run `Tools/make_region.py` to create the folder of the city in `Regions`.
3. Run `build.sh` again. The app uses the city closest to your window, up to 100 km away.

## Data

Positions come from adsb.fi, with adsb.lol as a backup. Both get a point rounded to half a degree. The location of your window stays on your Mac. The map and the address search are Apple's.

The São Paulo routes and frequencies come from the [adsb.lol history](https://github.com/adsblol/globe_history_2026) of December 19 to 21, 2026. They only keep positions, altitudes and totals. Frequencies count the flights within 30 km of the city center. About 10% of them came without a model and are left out of the model counts.

Magnetic north comes from NOAA's World Magnetic Model 2025.

## Contribute

Send a pull request. `build.sh` compiles, runs the tests and assembles the app. If you change the predictions, compare before and after with `Tools/replay.swift`.

Ideas looking for an owner:

1. Versions for other systems, such as Windows and Linux.
2. Versions for iPhone and Android.
3. Alerts through other channels, such as Telegram, Slack or email.
4. Route prediction for other cities.

## License

The code is open source under the [MIT license](LICENSE). The files in `Regions` follow the [ODbL](Regions/LICENSE.md), the license of adsb.lol. adsb.fi only allows personal, non-commercial use of its data and asks for credit with a link.
