# TV Remote for LG webOS
> SwiftUI iPhone remote (iOS 17+) for LG webOS TVs with a motion pointer. Unfinished: it compiles but has never been run on an iPhone.

- Raw files: https://raw.githubusercontent.com/liyakattonmoy/tv-air-remote/main/<path>
- README.md: features, status, install. INSTALL.md: AltStore steps
- Unsigned app: https://github.com/liyakattonmoy/tv-air-remote/releases/latest/download/TVRemote.ipa (each user signs it with their own Apple ID)
- Remote/TVLink.swift: LG SSAP connection (wss port 3001), pairing, pointer, typing, power
- Remote/AirMouse.swift: gyroscope pointer. Remote/Finder.swift: finds the TV. Remote/RemoteView.swift: screen
- webOS 4 notes: deleteCharacters removes one letter per request; send edits one at a time
- Ready-made alternative by another developer: https://apps.apple.com/us/app/open-remote-for-lg/id6832146804
- Related: https://github.com/liyakattonmoy/home-player-webos
