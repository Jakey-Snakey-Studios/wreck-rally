# Wreck Rally: App Store Build

This folder turns the Wreck Rally web game (in the folder above, ../) into an iPhone and iPad app with Capacitor. Everything runs offline inside the app, with phone vibration (haptics) and Game Center.

## What You Need
1. A Mac with Xcode 16 or newer (free from the Mac App Store).
2. Node.js 20 or newer (https://nodejs.org).
3. An Apple Developer Program membership.

## Build It
In Terminal, from this folder:

```
npm install
npm run ios
```

That copies the latest game into the app, sets up the iOS project and opens it in Xcode.

In Xcode:
1. Click App in the left sidebar, then the Signing & Capabilities tab. Pick your team. The bundle ID is com.jakeysnakeystudios.wreckrally (change it if Apple says it is taken).
2. Check that Game Center is listed under capabilities (it comes from App.entitlements). If not, click + Capability and add Game Center.
3. Plug in your iPhone or iPad, pick it at the top and press Run to test.
4. When it plays well: Product > Archive, then Distribute App > App Store Connect.

## App Store Connect
1. Create a new app: name Wreck Rally, bundle ID as above, SKU wreckrally.
2. Paste the text from store/listing.md and upload the screenshots in store/screens.
3. Privacy: choose Data Not Collected and use the privacy policy link in the listing.
4. Under Game Center, add the leaderboards and achievements listed in store/listing.md, with the same IDs.
5. Pick the build you uploaded and submit for review.

## Updating The Game Later
Edit ../wreck-rally/index.html as usual, then run `npm run ios` again and archive a new build with a higher version number.
