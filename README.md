# YuCan

A speaking game for learning Cantonese and Mandarin. A fat carp leaps up a waterfall, one pool per word. Hear a word, say it back, and he leaps. At the top he clears the Dragon Gate and becomes a dragon, as in the old legend. *Yu* (魚) is fish. Say a word from memory five times, with no help, and it becomes a sticker.

**Play:** https://raymondchen2.github.io/ChineseFrogger/ (Safari or Chrome, with the mic allowed)

## Run it on your computer

There is nothing to install or build. In this folder run `python3 -m http.server 8000`, then open http://localhost:8000. Opening `index.html` directly mostly works, but browsers ask for the mic every time.

## Ways to help

- **Speak Cantonese or Mandarin?** Check the words and tones in `index.html` (search for `DECKS`) and open an issue for anything that sounds off.
- **Mic not working?** Tap **Check my mic**, then **Copy a report**, and paste it into an issue. The report lists your browser, your mic's name and the words the game heard. Read it before you post it.
- **Want to code?** Make a branch, change it, run the test below and open a pull request.

## Add a word

1. In `index.html`, find `DECKS` and add a `word(...)` line to a category: English, drawing name, then the Cantonese characters and Jyutping, then the Mandarin characters, Pinyin with tone numbers, and Pinyin with tone marks. Use `/` between accepted readings. Other everyday ways to say it go in `also`.
2. Add a drawing with the same name to `ART`. Each one sits on y=0 and is about 100 wide.
3. Every character must be in `jyut.js` or `pinyin.js`, or the word can never be marked right. The test catches this.

A new category also needs an entry in `CATS`. Set `close: true` when its words sound alike or contain each other, as days and months do.

## Test

    pip install playwright && playwright install chromium
    python tests/play_test.py

It plays every category in both languages against a stand-in speech engine, including one that copies a Safari bug. It does not test a real microphone, so try that yourself too.

## The iPhone app

`ios/` holds a small app that runs this same game with the iPhone's own speech recognition and voices. It copies the web files in when it builds, so there is only one game to edit.

To put it on your own iPhone for free you need a Mac with Xcode 16 or newer, and iOS 17 or newer on the phone:

1. Open `ios/YuCan.xcodeproj`.
2. In Xcode's settings, add your Apple Account.
3. Select the YuCan target, open **Signing & Capabilities** and choose your name as the team. If the bundle identifier is taken, change it to something unique.
4. Plug in the phone, pick it at the top of the window and press Run. The phone may ask you to turn on Developer Mode and to trust your account.

Installed this way, the app stops opening after 7 days until you press Run again.

## How listening works

The game uses the browser's own speech recognition, which may send audio to Apple or Google. It compares sounds, not characters, so a homophone still counts. In Safari, the page speaks before every listen and never cuts a session short, because Safari can stop hearing otherwise ([WebKit bug 321436](https://bugs.webkit.org/show_bug.cgi?id=321436)). If it goes deaf anyway, the game offers a one-tap reload that keeps the climb.

Raise the version number near the bottom of the home screen with each release.
