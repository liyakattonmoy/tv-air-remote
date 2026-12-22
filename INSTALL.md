# Put TV Remote on your iPhone

Keep Xcode until step 27 works.

## What you need

- A cable to connect the iPhone to the Mac
- Mac, iPhone and TV on the same Wi-Fi
- `TVRemote.ipa` (the app file) in the `tv-remote` folder
- A free Apple ID (you can make a separate one for this)

There are 27 short steps.

AltServer uses your Apple ID and password to sign in to Apple; its makers say they go nowhere else.

## Get AltStore on your iPhone

1. On the Mac, download [AltServer](https://cdn.altstore.io/file/altstore/altserver.zip).
2. Double-click the download.
3. Drag **AltServer** into **Applications**.
4. Open it. Its icon appears in the top bar.
5. Connect the iPhone by cable and unlock it.
6. Tap **Trust** on the iPhone if asked.
7. In Finder's sidebar, click your iPhone.
8. Under **General**, tick **Show this iPhone when on Wi-Fi**.
9. Click **Apply**.
10. Click the AltServer icon, then **Install AltStore**, then your iPhone.
11. Enter your Apple ID and password, and a code if asked.
12. Wait for the message saying AltStore is installed.
13. On the iPhone, open **Settings > General > VPN & Device Management**.
14. Tap your Apple ID, then **Trust**.
15. Go to **Settings > Privacy & Security > Developer Mode** and turn it on.
16. Tap **Restart**.
17. Unlock the phone, tap **Enable** and enter your passcode.
18. Open **AltStore**. Sign in with the same Apple ID if asked (may look slightly different).

## Install TV Remote

19. In Finder, right-click `TVRemote.ipa` and choose **Share > AirDrop**, then your iPhone (may look slightly different).
20. On the iPhone, save it to **Files** (may look slightly different).
21. In AltStore, open **My Apps**, tap **+** and choose `TVRemote.ipa` (may look slightly different).

Don't use AltServer's "Sideload .ipa" item: those apps don't renew themselves.

## Open it the first time

22. Turn on the TV and open **TV Remote**.
23. Tap **Allow** when asked about your local network.
24. Choose **Yes** on the TV.

## Make it renew itself

The app stops opening after 7 days unless renewed.

25. On the Mac, click the AltServer icon and turn on **Launch at Login**.
26. In AltStore's **Settings**, turn on **Background Refresh**. In the iPhone's **Settings > General > Background App Refresh**, allow AltStore too (may look slightly different).
27. In AltStore, open **My Apps** and tap **Refresh All**.

Renewal needs the Mac awake, AltServer running and the same Wi-Fi. It can still fail.

**Weekly backup:** repeat step 27 every Sunday.

## If something goes wrong

**Error -22410 when signing in**

1. Click the AltServer icon and choose **Check for Updates**.
2. Install any update, then try step 10 again.
3. If it still fails, try another day. This is a [known problem](https://github.com/altstoreio/AltStore/issues/1904).

**TV Remote won't open, but AltStore does**

Repeat step 27 with the Mac on.

**AltStore won't open either**

1. Don't delete AltStore.
2. Connect the iPhone by cable.
3. Repeat steps 10 to 12, then 27.
